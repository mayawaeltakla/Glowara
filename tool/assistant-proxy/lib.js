// منطق نقي لوكيل مساعد غلوارا (يُختبر بدون شبكة).

export const MAX_MESSAGES = 12;
export const MAX_CHARS = 1000;
export const MAX_TOTAL = 6000;
export const MAX_BODY = 16 * 1024;

/** النموذج ثابت في الشيفرة عمدًا: لا متغيّر بيئة يبدّله ولا مزوّد بديل ولا نموذج مدفوع. */
export const MODEL = '@cf/zai-org/glm-4.7-flash';
export const MAX_OUTPUT_TOKENS = 400;

// أسعار GLM-4.7-Flash بالنيورون لكل مليون رمز (من صفحة Cloudflare Workers AI Pricing).
export const NEURONS_PER_M_INPUT = 5500;
export const NEURONS_PER_M_OUTPUT = 36400;
/** الحصة المجانية اليومية على خطة Workers Free (تُصفَّر 00:00 UTC). */
export const FREE_DAILY_NEURONS = 10000;
/** نترك هامشًا: لا نخطط لاستهلاك أكثر من 90% من الحصة. */
export const FREE_BUDGET_SHARE = 0.9;
/** عبء قالب المحادثة لكل رسالة (تقدير بالرموز). */
const TEMPLATE_TOKENS_PER_MESSAGE = 12;

/**
 * تقدير متحفّظ جدًا لأقصى نيورونات طلب واحد، مبني على الحدود الفعلية في الكود:
 * - المدخلات: مجموع الأحرف الأقصى (MAX_TOTAL) + أطول تعليمات نظام + عبء القالب،
 *   بافتراض رمز واحد لكل حرف (أسوأ من العربية والإنجليزية الفعليتين).
 * - المخرجات: MAX_OUTPUT_TOKENS كاملة (max_completion_tokens)؛ التفكير مُعطَّل فلا رموز إضافية.
 * تقدير لا قياس؛ الحد النهائي الحقيقي هو إيقاف Cloudflare عند نفاد الحصة.
 */
export function estimateMaxNeuronsPerRequest() {
  const system = Math.max(systemPrompt('ar').length, systemPrompt('en').length);
  const inputTokens = MAX_TOTAL + system + (MAX_MESSAGES + 1) * TEMPLATE_TOKENS_PER_MESSAGE;
  return (inputTokens * NEURONS_PER_M_INPUT + MAX_OUTPUT_TOKENS * NEURONS_PER_M_OUTPUT) / 1e6;
}

/** أكبر عدد طلبات يوميًا يبقي أسوأ استهلاك مقدَّر ضمن [FREE_BUDGET_SHARE] من الحصة. */
export function maxSafeGlobalRequests() {
  return Math.floor((FREE_DAILY_NEURONS * FREE_BUDGET_SHARE) / estimateMaxNeuronsPerRequest());
}

/**
 * هل الخطأ هو نفاد الحصة المجانية اليومية؟ الرسمي: «Account limited» رمز 3036 وHTTP 429
 * ("You have used up your daily free allocation of 10,000 neurons").
 * لا يخلط مع 3040 (سعة مؤقتة) ولا 5028/410 (نموذج متوقف) ولا 5035 (يتطلب خطة مدفوعة).
 */
export function isQuotaError(err) {
  const text = `${err?.message ?? ''} ${err?.code ?? ''} ${typeof err === 'string' ? err : ''}`;
  if (/\b(3040|5028|5035)\b/.test(text)) return false;
  return /\b3036\b|daily free allocation/i.test(text);
}

/** سعة مؤقتة عند Cloudflare (3040/429): ليست نفاد حصة. */
export function isCapacityError(err) {
  const text = `${err?.message ?? ''} ${err?.code ?? ''} ${typeof err === 'string' ? err : ''}`;
  return /\b3040\b|capacity temporarily exceeded/i.test(text);
}

/**
 * يستخرج نص الرد من استجابة Workers AI. GLM-4.7-Flash يرجع شكل Chat Completions
 * (choices[0].message.content)؛ يُقبل أيضًا شكل {response}. لا يُستعمل reasoning_content أبدًا،
 * ولا ما قبل وسم </think> إن ظهر.
 */
export function extractReply(out) {
  let text = '';
  if (typeof out === 'string') text = out;
  else if (typeof out?.response === 'string') text = out.response;
  else if (typeof out?.choices?.[0]?.message?.content === 'string') text = out.choices[0].message.content;
  const cut = text.lastIndexOf('</think>');
  if (cut >= 0) text = text.slice(cut + '</think>'.length);
  return text.trim();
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
