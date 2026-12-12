import test from 'node:test';
import assert from 'node:assert/strict';
import { handle } from '../worker.js';
import { validateChat, systemPrompt } from '../lib.js';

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
const okFetch = (text = 'أهلًا بكِ') => async () => new Response(JSON.stringify({ content: [{ type: 'text', text }] }), { status: 200 });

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

test('relays the chat to Claude with the owner key and returns only the reply', async () => {
  let seen;
  const fetchFn = async (url, init) => {
    seen = { url, init, body: JSON.parse(init.body) };
    return new Response(JSON.stringify({ content: [{ type: 'text', text: 'ردّ لطيف' }] }), { status: 200 });
  };
  const res = await handle(req(chat()), { ANTHROPIC_API_KEY: 'k-test' }, NOW, { counter: counter(), fetch: fetchFn });
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { reply: 'ردّ لطيف' });
  assert.equal(seen.url, 'https://api.anthropic.com/v1/messages');
  assert.equal(seen.init.headers['x-api-key'], 'k-test');
  assert.equal(seen.body.model, 'claude-haiku-5-5');
  assert.deepEqual(seen.body.messages, [{ role: 'user', content: 'مرحبا' }]);
  assert.ok(seen.body.max_tokens <= 500);
});

test('the user id is never forwarded upstream', async () => {
  let raw;
  await handle(req(chat()), { ANTHROPIC_API_KEY: 'k' }, NOW, { counter: counter(), fetch: async (u, i) => ((raw = i.body), okFetch()()) });
  assert.equal(raw.includes(ID), false);
});

test('not configured without the secret; non-POST is 404; OPTIONS is 204', async () => {
  assert.equal((await handle(req(chat()), {}, NOW, { counter: counter() })).status, 503);
  assert.equal((await handle(req(null, 'GET'), { ANTHROPIC_API_KEY: 'k' }, NOW)).status, 404);
  assert.equal((await handle(req(null, 'OPTIONS'), {}, NOW)).status, 204);
});

test('bad input is rejected before any upstream call', async () => {
  let called = false;
  const res = await handle(req('{"id":1}'), { ANTHROPIC_API_KEY: 'k' }, NOW, { counter: counter(), fetch: async () => ((called = true), okFetch()()) });
  assert.equal(res.status, 400);
  assert.equal(called, false);
});

test('per-user daily limit, per-ip limit and global cap return 429', async () => {
  const env = { ANTHROPIC_API_KEY: 'k', DAILY_PER_ID: '2', DAILY_PER_IP: '100', DAILY_GLOBAL: '100' };
  const c = counter();
  const run = () => handle(req(chat()), env, NOW, { counter: c, fetch: okFetch() });
  assert.equal((await run()).status, 200);
  assert.equal((await run()).status, 200);
  const third = await run();
  assert.equal(third.status, 429);
  assert.equal((await third.json()).error, 'limit');

  const c2 = counter();
  const env2 = { ANTHROPIC_API_KEY: 'k', DAILY_GLOBAL: '1' };
  await handle(req(chat()), env2, NOW, { counter: c2, fetch: okFetch() });
  const busy = await handle(req(chat({ id: 'b'.repeat(32) })), env2, NOW, { counter: c2, fetch: okFetch() });
  assert.equal(busy.status, 429);
  assert.equal((await busy.json()).error, 'busy');

  const c3 = counter();
  const env3 = { ANTHROPIC_API_KEY: 'k', DAILY_PER_IP: '1' };
  const hdr = { 'CF-Connecting-IP': '1.2.3.4' };
  await handle(req(chat(), 'POST', hdr), env3, NOW, { counter: c3, fetch: okFetch() });
  const ipLimited = await handle(req(chat({ id: 'c'.repeat(32) }), 'POST', hdr), env3, NOW, { counter: c3, fetch: okFetch() });
  assert.equal(ipLimited.status, 429);
});

test('the raw ip is never used as a counter key', async () => {
  const keys = [];
  const c = async (k) => (keys.push(k), 1);
  await handle(req(chat(), 'POST', { 'CF-Connecting-IP': '9.9.9.9' }), { ANTHROPIC_API_KEY: 'k' }, NOW, { counter: c, fetch: okFetch() });
  assert.ok(keys.every((k) => !k.includes('9.9.9.9')));
});

test('upstream errors and empty replies become a clean 502', async () => {
  const env = { ANTHROPIC_API_KEY: 'k' };
  const bad = async () => new Response('boom', { status: 500 });
  assert.equal((await handle(req(chat()), env, NOW, { counter: counter(), fetch: bad })).status, 502);
  const boom = async () => { throw new Error('net'); };
  assert.equal((await handle(req(chat()), env, NOW, { counter: counter(), fetch: boom })).status, 502);
  const empty = async () => new Response(JSON.stringify({ content: [] }), { status: 200 });
  assert.equal((await handle(req(chat()), env, NOW, { counter: counter(), fetch: empty })).status, 502);
  const res = await handle(req(chat()), env, NOW, { counter: counter(), fetch: bad });
  assert.equal(JSON.stringify(await res.json()).includes('boom'), false, 'no upstream details leak');
});
