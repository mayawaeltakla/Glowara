// وكيل مساعد غلوارا (Cloudflare Worker + D1). يمرّر محادثة المستخدمة إلى Claude API
// بمفتاح تملكينه أنتِ (سرّ ANTHROPIC_API_KEY في Cloudflare، لا في أي ملف).
//
// لا يخزّن نصوص المحادثات ولا الردود ولا IP. يخزّن فقط عدّادات يومية للحدّ من الاستهلاك،
// وتُحذف عدّادات الأيام السابقة. لا يرى بيانات التطبيق: يستلم فقط ما تكتبه المستخدمة هنا.

import { dayKey, intEnv, sha256Hex, systemPrompt, validateChat } from './lib.js';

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
  if (!env.ANTHROPIC_API_KEY) return json({ error: 'not-configured' }, 503);

  const checked = validateChat(await request.text());
  if (!checked.ok) return json({ error: checked.error }, 400);
  const { id, lang, messages } = checked.chat;

  const day = dayKey(now);
  const counter = deps.counter ?? d1Counter(env.DB, day);
  const ip = request.headers.get('CF-Connecting-IP') ?? 'unknown';
  const ipKey = 'ip:' + (await sha256Hex(`${ip}:${day}`)).slice(0, 32);

  // الحدّ الأعمّ أولًا حتى لا يُستهلك عدّاد المستخدمة عند تجاوز السقف العام.
  const perId = intEnv(env.DAILY_PER_ID, 20);
  const perIp = intEnv(env.DAILY_PER_IP, 60);
  const global = intEnv(env.DAILY_GLOBAL, 1000);
  if ((await counter('all')) > global) return json({ error: 'busy' }, 429);
  if ((await counter(ipKey)) > perIp) return json({ error: 'limit' }, 429);
  if ((await counter('id:' + id)) > perId) return json({ error: 'limit' }, 429);

  const fetchFn = deps.fetch ?? fetch;
  let res;
  try {
    res = await fetchFn('https://api.anthropic.com/v1/messages', {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-api-key': env.ANTHROPIC_API_KEY,
        'anthropic-version': '2023-06-01',
      },
      body: JSON.stringify({
        model: env.MODEL || 'claude-haiku-5-5',
        max_tokens: 500,
        system: systemPrompt(lang),
        messages,
      }),
    });
  } catch {
    return json({ error: 'upstream' }, 502);
  }
  if (!res.ok) return json({ error: 'upstream' }, 502);
  let data;
  try {
    data = await res.json();
  } catch {
    return json({ error: 'upstream' }, 502);
  }
  const reply = (data?.content ?? []).filter((p) => p?.type === 'text').map((p) => p.text).join('').trim();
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
