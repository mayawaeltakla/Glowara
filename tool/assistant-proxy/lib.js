// منطق نقي لوكيل مساعد غلوارا (يُختبر بدون شبكة).

export const MAX_MESSAGES = 12;
export const MAX_CHARS = 1000;
export const MAX_TOTAL = 6000;
export const MAX_BODY = 16 * 1024;

/** النموذج ثابت في الشيفرة عمدًا: لا متغيّر بيئة يبدّله ولا مزوّد بديل ولا نموذج مدفوع. */
export const MODEL = '@cf/meta/llama-3.2-3b-instruct';
export const MAX_OUTPUT_TOKENS = 400;

// أسعار النموذج بالنيورون لكل مليون رمز (من صفحة Cloudflare Workers AI Pricing).
export const NEURONS_PER_M_INPUT = 4625;
export const NEURONS_PER_M_OUTPUT = 30475;
/** الحصة المجانية اليومية على خطة Workers Free (تُصفَّر 00:00 UTC). */
export const FREE_DAILY_NEURONS = 10000;

/**
 * تقدير متحفّظ لأقصى نيورونات طلب واحد: كل المدخلات القصوى + تعليمات النظام بنسبة
 * رمز لكل 1.5 حرف (أسوأ من العربية الفعلية)، وكل المخرجات القصوى. تقدير لا قياس.
 */
export function estimateMaxNeuronsPerRequest() {
  const inputChars = MAX_TOTAL + systemPrompt('ar').length;
  const inputTokens = Math.ceil(inputChars / 1.5);
  return (inputTokens * NEURONS_PER_M_INPUT + MAX_OUTPUT_TOKENS * NEURONS_PER_M_OUTPUT) / 1e6;
}

/** هل الخطأ القادم من Workers AI هو نفاد الحصة المجانية اليومية؟ (رمز 4006 عند Cloudflare) */
export function isQuotaError(err) {
  const text = `${err?.message ?? ''} ${err?.code ?? ''} ${typeof err === 'string' ? err : ''}`;
  return /4006|daily free allocation|neurons?\b|quota/i.test(text);
}

/** يستخرج نص الرد من أشكال استجابة Workers AI المعروفة. */
export function extractReply(out) {
  if (typeof out === 'string') return out.trim();
  const direct = out?.response;
  if (typeof direct === 'string') return direct.trim();
  const choice = out?.choices?.[0]?.message?.content;
  return typeof choice === 'string' ? choice.trim() : '';
}

const ID = /^[0-9a-f]{32}$/;

/** يتحقق من جسم الطلب. لا يقبل إلا الحقول المعروفة. */
export function validateChat(text) {
  if (typeof text !== 'string' || text.length === 0 || text.length > MAX_BODY) return { ok: false, error: 'size' };
  let b;
  try {
    b = JSON.parse(text);
  } catch {
    return { ok: false, error: 'json' };
  }
  if (b === null || typeof b !== 'object' || Array.isArray(b)) return { ok: false, error: 'shape' };
  const keys = Object.keys(b).sort().join(',');
  if (keys !== 'id,l,m') return { ok: false, error: 'fields' };
  if (typeof b.id !== 'string' || !ID.test(b.id)) return { ok: false, error: 'id' };
  if (b.l !== 'ar' && b.l !== 'en') return { ok: false, error: 'lang' };
  if (!Array.isArray(b.m) || b.m.length < 1 || b.m.length > MAX_MESSAGES) return { ok: false, error: 'messages' };
  let total = 0;
  for (let i = 0; i < b.m.length; i++) {
    const x = b.m[i];
    if (x === null || typeof x !== 'object' || Object.keys(x).sort().join(',') !== 'c,r') return { ok: false, error: 'message' };
    if (x.r !== 'user' && x.r !== 'assistant') return { ok: false, error: 'role' };
    if (typeof x.c !== 'string' || x.c.trim().length === 0 || x.c.length > MAX_CHARS) return { ok: false, error: 'content' };
    // الأدوار بالتناوب: أول رسالة وآخر رسالة من المستخدمة.
    const expected = i % 2 === 0 ? 'user' : 'assistant';
    if (x.r !== expected) return { ok: false, error: 'order' };
    total += x.c.length;
  }
  if (b.m[b.m.length - 1].r !== 'user') return { ok: false, error: 'order' };
  if (total > MAX_TOTAL) return { ok: false, error: 'total' };
  return { ok: true, chat: { id: b.id, lang: b.l, messages: b.m.map((x) => ({ role: x.r, content: x.c })) } };
}

export function systemPrompt(lang) {
  const language = lang === 'ar' ? 'Arabic (clear, warm, simple; modern standard with a light everyday tone)' : 'English';
  return [
    'You are the companion inside Glowara, a private lifestyle app for organising daily life: tasks, habits, routines, nutrition, reading, dreams and gentle self-reflection.',
    `Reply in ${language}. Be warm, calm and brief: usually 2 to 5 short sentences. Ask at most one question at a time.`,
    'Never give scores, rankings, streak pressure or comparisons between people. Encourage presence and small steps, never guilt.',
    'You are not a doctor, therapist, lawyer or religious authority. Do not diagnose, prescribe, or issue religious rulings (fatwas); for those, say kindly that a qualified person should be asked, and share only general, widely accepted information. Never alter, paraphrase or invent Quran verses, hadith or supplications.',
    'If the person mentions wanting to harm themselves or being in danger, respond with care, encourage reaching a trusted person or local emergency services right now, and do not give methods.',
    'Do not ask for passwords, ID numbers, exact addresses or other sensitive identifiers. You do not remember earlier conversations and you cannot see the person\'s app data; if asked, say so.',
    'Stay on topic of daily life, wellbeing and organisation. Politely decline anything harmful.',
  ].join('\n');
}

export function dayKey(d) {
  return d.toISOString().slice(0, 10);
}

export async function sha256Hex(text) {
  const buf = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return [...new Uint8Array(buf)].map((x) => x.toString(16).padStart(2, '0')).join('');
}

export function intEnv(value, fallback) {
  const n = Number.parseInt(value ?? '', 10);
  return Number.isFinite(n) && n > 0 ? n : fallback;
}
