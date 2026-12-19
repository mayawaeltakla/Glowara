// وكيل مساعد غلوارا (Cloudflare Worker + D1 + Workers AI). يمرّر محادثة المستخدمة إلى
// Cloudflare Workers AI عبر الـbinding باسم AI (env.AI.run). لا مفتاح API ولا مزوّد خارجي
// ولا نموذج مدفوع: عند نفاد الحصة المجانية اليومية يتوقّف المساعد برسالة واضحة.
//
// لا يخزّن نصوص المحادثات ولا الردود ولا IP. يخزّن فقط عدّادات يومية للحدّ من الاستهلاك،
// وتُحذف عدّادات الأيام السابقة. لا يرى بيانات التطبيق: يستلم فقط ما تكتبه المستخدمة هنا.

import {
  MAX_OUTPUT_TOKENS,
  MODEL,
  dayKey,
  extractReply,
  intEnv,
  isCapacityError,
  isQuotaError,
  sha256Hex,
  systemPrompt,
  validateChat,
} from './lib.js';

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type',
  'Access-Control-Max-Age': '86400',
};

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', ...CORS },
  });
}

/** عدّاد يومي في D1: يزيد ويرجع القيمة الجديدة. */
export function d1Counter(db, day) {
  return async (key) => {
    const row = await db
      .prepare('INSERT INTO usage (day, key, n) VALUES (?, ?, 1) ON CONFLICT(day, key) DO UPDATE SET n = n + 1 RETURNING n')
      .bind(day, key)
      .first();
    return row?.n ?? 1;
  };
}

export async function handle(request, env, now = new Date(), deps = {}) {
  if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
  if (request.method !== 'POST') return json({ error: 'not-found' }, 404);
  const ai = deps.ai ?? env.AI;
  if (!ai || typeof ai.run !== 'function') return json({ error: 'not-configured' }, 503);

  const checked = validateChat(await request.text());
  if (!checked.ok) return json({ error: checked.error }, 400);
  const { id, lang, messages } = checked.chat;

  const day = dayKey(now);
  const counter = deps.counter ?? d1Counter(env.DB, day);
  const ip = request.headers.get('CF-Connecting-IP') ?? 'unknown';
  const ipKey = 'ip:' + (await sha256Hex(`${ip}:${day}`)).slice(0, 32);

  // الحدّ الأعمّ أولًا حتى لا يُستهلك عدّاد المستخدمة عند تجاوز السقف العام.
  const perId = intEnv(env.DAILY_PER_ID, 10);
  const perIp = intEnv(env.DAILY_PER_IP, 30);
  const global = intEnv(env.DAILY_GLOBAL, 160);
  if ((await counter('all')) > global) return json({ error: 'busy' }, 429);
  if ((await counter(ipKey)) > perIp) return json({ error: 'limit' }, 429);
  if ((await counter('id:' + id)) > perId) return json({ error: 'limit' }, 429);

  let out;
  try {
    out = await ai.run(MODEL, {
      messages: [{ role: 'system', content: systemPrompt(lang) }, ...messages],
      // max_tokens مهجور لصالح max_completion_tokens. التفكير مُعطَّل (الافتراضي مفعّل) لتوفير النيورونات.
      max_completion_tokens: MAX_OUTPUT_TOKENS,
      temperature: 0.6,
      chat_template_kwargs: { enable_thinking: false },
    });
  } catch (err) {
    // نفاد الحصة المجانية: لا بديل مدفوعًا ولا إعادة محاولة. لا تُسرَّب تفاصيل الخطأ.
    if (isQuotaError(err)) return json({ error: 'quota' }, 429);
    if (isCapacityError(err)) return json({ error: 'busy' }, 429);
    return json({ error: 'upstream' }, 502);
  }
  const reply = extractReply(out);
  if (!reply) return json({ error: 'empty' }, 502);
  return json({ reply: reply.slice(0, 3000) });
}

export default {
  async fetch(request, env, ctx) {
    const res = await handle(request, env);
    // تنظيف عدّادات الأيام السابقة (لا بيانات أخرى تُحفظ).
    if (request.method === 'POST' && env.DB) {
      ctx.waitUntil(env.DB.prepare('DELETE FROM usage WHERE day < ?').bind(dayKey(new Date(Date.now() - 2 * 86400000))).run());
    }
    return res;
  },
};
