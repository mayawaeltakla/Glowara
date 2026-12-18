import test from 'node:test';
import assert from 'node:assert/strict';
import { handle } from '../worker.js';
import { readFileSync } from 'node:fs';
import { validateChat, systemPrompt, MODEL, MAX_OUTPUT_TOKENS, estimateMaxNeuronsPerRequest, FREE_DAILY_NEURONS, isQuotaError, extractReply } from '../lib.js';

const ID = 'a'.repeat(32);
const NOW = new Date('2026-12-12T10:00:00Z');
const chat = (over = {}) => JSON.stringify({ id: ID, l: 'ar', m: [{ r: 'user', c: 'مرحبا' }], ...over });
const req = (body, method = 'POST', headers = {}) => new Request('https://x.test/chat', { method, body: method === 'POST' ? body : undefined, headers });

function counter() {
  const m = new Map();
  return async (k) => {
    m.set(k, (m.get(k) ?? 0) + 1);
    return m.get(k);
  };
}
const okAi = (text = 'أهلًا بكِ') => ({ run: async () => ({ response: text }) });
const ENV = {};

test('validateChat accepts a normal chat and rejects malformed ones', () => {
  assert.equal(validateChat(chat()).ok, true);
  assert.equal(validateChat('nope').ok, false);
  assert.equal(validateChat(chat({ extra: 1 })).error, 'fields');
  assert.equal(validateChat(chat({ id: 'short' })).error, 'id');
  assert.equal(validateChat(chat({ l: 'fr' })).error, 'lang');
  assert.equal(validateChat(chat({ m: [] })).error, 'messages');
  assert.equal(validateChat(chat({ m: [{ r: 'assistant', c: 'x' }] })).error, 'order');
  assert.equal(validateChat(chat({ m: [{ r: 'user', c: 'a' }, { r: 'assistant', c: 'b' }] })).error, 'order');
  assert.equal(validateChat(chat({ m: [{ r: 'user', c: 'x'.repeat(1001) }] })).error, 'content');
  assert.equal(validateChat(chat({ m: [{ r: 'user', c: '  ' }] })).error, 'content');
  assert.equal(validateChat(chat({ m: [{ r: 'system', c: 'x' }] })).error, 'role');
  assert.equal(validateChat(chat({ m: [{ r: 'user', c: 'x', k: 1 }] })).error, 'message');
  const many = Array.from({ length: 13 }, (_, i) => ({ r: i % 2 ? 'assistant' : 'user', c: 'x' }));
  assert.equal(validateChat(chat({ m: many })).error, 'messages');
});

test('the system prompt sets safety rules and the language', () => {
  const ar = systemPrompt('ar');
  assert.match(ar, /Arabic/);
  assert.match(ar, /fatwa|religious rulings/);
  assert.match(ar, /harm themselves/);
  assert.match(systemPrompt('en'), /English/);
});

test('calls Cloudflare Workers AI through env.AI.run with the fixed free model and returns only the reply', async () => {
  let seen;
  const ai = { run: async (model, input) => ((seen = { model, input }), { response: 'ردّ لطيف' }) };
  const res = await handle(req(chat()), { AI: ai }, NOW, { counter: counter() });
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { reply: 'ردّ لطيف' });
  assert.equal(seen.model, '@cf/meta/llama-3.2-3b-instruct');
  assert.equal(seen.model, MODEL);
  assert.equal(seen.input.messages[0].role, 'system');
  assert.deepEqual(seen.input.messages.slice(1), [{ role: 'user', content: 'مرحبا' }]);
  assert.equal(seen.input.max_tokens, MAX_OUTPUT_TOKENS);
});

test('replies in Arabic and in English (language is set in the system prompt and the reply passes through)', async () => {
  for (const [l, text] of [['ar', 'أهلًا بكِ'], ['en', 'Hello there']]) {
    let sys;
    const ai = { run: async (_m, input) => ((sys = input.messages[0].content), { response: text }) };
    const res = await handle(req(chat({ l, m: [{ r: 'user', c: l === 'ar' ? 'مرحبا' : 'hi' }] })), { AI: ai }, NOW, { counter: counter() });
    assert.equal((await res.json()).reply, text);
    assert.match(sys, l === 'ar' ? /Arabic/ : /English/);
  }
});

test('also understands the OpenAI-style response shape', () => {
  assert.equal(extractReply({ choices: [{ message: { content: ' hi ' } }] }), 'hi');
  assert.equal(extractReply({ response: ' x ' }), 'x');
  assert.equal(extractReply(' y '), 'y');
  assert.equal(extractReply({}), '');
  assert.equal(extractReply(null), '');
});

test('the user id is never forwarded to the model', async () => {
  let raw;
  const ai = { run: async (_m, input) => ((raw = JSON.stringify(input)), { response: 'ok' }) };
  await handle(req(chat()), { AI: ai }, NOW, { counter: counter() });
  assert.equal(raw.includes(ID), false);
});

test('needs no API key or secret: only the AI binding', async () => {
  const res = await handle(req(chat()), { AI: okAi() }, NOW, { counter: counter() });
  assert.equal(res.status, 200);
});

test('not configured without the AI binding; non-POST is 404; OPTIONS is 204', async () => {
  assert.equal((await handle(req(chat()), {}, NOW, { counter: counter() })).status, 503);
  assert.equal((await handle(req(null, 'GET'), { AI: okAi() }, NOW)).status, 404);
  assert.equal((await handle(req(null, 'OPTIONS'), {}, NOW)).status, 204);
});

test('bad input is rejected before the model is called', async () => {
  let called = false;
  const ai = { run: async () => ((called = true), { response: 'x' }) };
  const res = await handle(req('{"id":1}'), { AI: ai }, NOW, { counter: counter() });
  assert.equal(res.status, 400);
  assert.equal(called, false);
});

test('per-user daily limit, per-ip limit and global cap return 429 and never call the model past the limit', async () => {
  let calls = 0;
  const ai = { run: async () => (calls++, { response: 'ok' }) };
  const env = { AI: ai, DAILY_PER_ID: '2', DAILY_PER_IP: '100', DAILY_GLOBAL: '100' };
  const c = counter();
  const run = () => handle(req(chat()), env, NOW, { counter: c });
  assert.equal((await run()).status, 200);
  assert.equal((await run()).status, 200);
  const third = await run();
  assert.equal(third.status, 429);
  assert.equal((await third.json()).error, 'limit');
  assert.equal(calls, 2);

  const c2 = counter();
  const env2 = { AI: okAi(), DAILY_GLOBAL: '1' };
  await handle(req(chat()), env2, NOW, { counter: c2 });
  const busy = await handle(req(chat({ id: 'b'.repeat(32) })), env2, NOW, { counter: c2 });
  assert.equal(busy.status, 429);
  assert.equal((await busy.json()).error, 'busy');

  const c3 = counter();
  const env3 = { AI: okAi(), DAILY_PER_IP: '1' };
  const hdr = { 'CF-Connecting-IP': '1.2.3.4' };
  await handle(req(chat(), 'POST', hdr), env3, NOW, { counter: c3 });
  const ipLimited = await handle(req(chat({ id: 'c'.repeat(32) }), 'POST', hdr), env3, NOW, { counter: c3 });
  assert.equal(ipLimited.status, 429);
});

test('the raw ip is never used as a counter key', async () => {
  const keys = [];
  const c = async (k) => (keys.push(k), 1);
  await handle(req(chat(), 'POST', { 'CF-Connecting-IP': '9.9.9.9' }), { AI: okAi() }, NOW, { counter: c });
  assert.ok(keys.every((k) => !k.includes('9.9.9.9')));
});

test('when the free daily allocation runs out the worker answers "quota" and does not retry or fall back', async () => {
  let calls = 0;
  const ai = { run: async () => { calls++; throw new Error('4006: you have used up your daily free allocation of 10,000 neurons. Please upgrade to Cloudflare\'s Workers Paid plan'); } };
  const res = await handle(req(chat()), { AI: ai }, NOW, { counter: counter() });
  assert.equal(res.status, 503);
  assert.deepEqual(await res.json(), { error: 'quota' });
  assert.equal(calls, 1, 'exactly one attempt, no fallback model, no retry');
  assert.equal(JSON.stringify(await (await handle(req(chat()), { AI: ai }, NOW, { counter: counter() })).json()).includes('Paid'), false, 'no provider text leaks');
  assert.equal(isQuotaError(new Error('4006 neurons')), true);
  assert.equal(isQuotaError(new Error('boom')), false);
});

test('other model errors and empty replies become a clean 502 without details', async () => {
  const boom = { run: async () => { throw new Error('secret internal detail'); } };
  const res = await handle(req(chat()), { AI: boom }, NOW, { counter: counter() });
  assert.equal(res.status, 502);
  assert.equal(JSON.stringify(await res.json()).includes('secret'), false);
  const empty = { run: async () => ({ response: '' }) };
  assert.equal((await handle(req(chat()), { AI: empty }, NOW, { counter: counter() })).status, 502);
});

test('the default global cap keeps the worst-case estimate under the free allocation', () => {
  const toml = readFileSync(new URL('../wrangler.toml', import.meta.url), 'utf8');
  const cap = Number(/DAILY_GLOBAL\s*=\s*"(\d+)"/.exec(toml)[1]);
  const worst = estimateMaxNeuronsPerRequest();
  assert.ok(worst > 0 && worst < 100, `estimate ${worst}`);
  assert.ok(cap * worst < FREE_DAILY_NEURONS, `${cap} x ${worst} must stay below ${FREE_DAILY_NEURONS}`);
});

test('no Anthropic or paid-provider path, no API key, and the binding is declared', () => {
  const dir = new URL('../', import.meta.url);
  for (const f of ['worker.js', 'lib.js', 'wrangler.toml']) {
    const text = readFileSync(new URL(f, dir), 'utf8');
    assert.equal(/anthropic|api\.anthropic|ANTHROPIC|x-api-key|claude-/i.test(text), false, f);
    assert.equal(/openai|api\.openai|OPENAI/i.test(text), false, f);
  }
  const toml = readFileSync(new URL('wrangler.toml', dir), 'utf8');
  assert.match(toml, /\[ai\][\s\S]*binding\s*=\s*"AI"/);
  const worker = readFileSync(new URL('worker.js', dir), 'utf8');
  assert.equal(/\bfetch\(/.test(worker.replace(/async fetch\(request/, '')), false, 'the worker makes no outbound fetch');
});
