import { test } from 'node:test';
import assert from 'node:assert/strict';
import { registerHooks } from 'node:module';

registerHooks({resolve(specifier, context, next) {
  if (['./quota','./policy','./burmese'].includes(specifier)) specifier += '.ts';
  return next(specifier, context);
}});
const {default: worker} = await import('../src/index.ts');

test('live fallback translates in all eight directions with correct target and numbers', async () => {
  for (const [language, phrase] of Object.entries({en:'Hello', th:'สวัสดี', ja:'こんにちは', 'zh-Hans':'你好'})) {
    for (const reverse of [false,true]) {
      const {env,send} = fixture();
      const [from,to] = reverse ? [language,'my'] : ['my',language];
      const target = (reverse ? 'မင်္ဂလာပါ' : phrase) + ' 45';
      let route;
      env.AI.run = async (model, args) => {
        if (!model.includes('m2m100')) return {response:'wrong 99'};
        route = [args.source_lang,args.target_lang];
        return {translated_text:target};
      };
      const res = await send({from,to,text:(reverse ? phrase : 'မင်္ဂလာပါ')+' 45',live:true});
      assert.equal((await res.json()).translated,target);
      assert.deepEqual(route,[from,to].map(x=>x==='zh-Hans'?'zh':x));
    }
  }
});

function fixture() {
  const kv = new Map();
  const stats = {runs: 0, charges: 0, reads: 0, lastTtl: undefined, lastEdgeCacheControl: ''};
  globalThis.caches = {default: {match: async () => undefined, put: async (_req, res) => {
    stats.lastEdgeCacheControl = res.headers.get('Cache-Control') ?? '';
  }}};
  const env = {
    APP_API_TOKEN: crypto.randomUUID(),
    TRANSLATE_CACHE: {
      get: async k => {stats.reads++; return kv.get(k) ?? null;},
      put: async (k,v,opts) => {
        stats.lastTtl = opts?.expirationTtl;
        kv.set(k,v);
      },
    },
    MONTHLY_QUOTA: {idFromName: x=>x, get:()=>({fetch:async()=>{
      stats.charges++; return new Response(null,{status:204});
    }})},
    AI: {run: async model => {
      stats.runs++;
      return model.includes('m2m100') ? {translated_text:'hello'} : {};
    }},
  };
  async function send(extra={}) {
    const pending = [];
    const req = new Request('https://example.invalid/v1/translate', {
      method:'POST',
      headers: {'Content-Type':'application/json','X-App-Token':env.APP_API_TOKEN},
      body:JSON.stringify({text:'မင်္ဂလာပါ',from:'my',to:'en',...extra}),
    });
    const res = await worker.fetch(req, env, {waitUntil:p=>pending.push(p)});
    await Promise.all(pending);
    return res;
  }
  return {stats,send,kv,env};
}

test('localized amounts survive but transposed units never leave or enter cache', async () => {
  const {env,send,kv} = fixture();
  let answer = '၅၀၀ ဘတ်';
  env.AI.run = async () => ({response:answer,translated_text:answer});
  assert.equal((await send({text:'฿500',from:'en',to:'my',live:true})).status,200);
  answer = '$500 + ฿20';
  const bad = await send({text:'$20 + ฿500',from:'en',to:'my',live:true});
  assert.equal(bad.status,422);
  assert.equal((await bad.json()).error,'value_mismatch');
  assert.equal(kv.size,1);
});

test('fallback hits the same cache key and only bills once', async () => {
  const {stats,send,kv} = fixture();
  const result = await (await send()).json();
  assert.equal(result.translated,'hello');
  assert.equal(result.fallback,true);
  assert.equal((await (await send()).json()).cached,true);
  assert.equal(stats.runs,2);
  assert.equal(stats.charges,1);
  assert.equal(stats.lastTtl,600);
  assert.equal(stats.lastEdgeCacheControl,'public, max-age=600');
  assert.equal(kv.size,1);
});
test('medical and recent turns bypass both shared reads and writes', async () => {
  const {stats,send,kv} = fixture();
  assert.equal((await send({context:'medical'})).status,200);
  assert.equal((await send({recentTurns:[{source:'x',translated:'y'}]})).status,200);
  assert.equal(stats.reads,0);
  assert.equal(kv.size,0);
});
test('invalid context and byte overflow fail before inference', async () => {
  const {send,stats} = fixture();
  assert.equal((await send({recentTurns:[null]})).status,400);
  assert.equal((await send({recentTurns:[{source:'က'.repeat(4200),translated:'x'}]})).status,413);
  assert.equal(stats.runs,0);
});
test('missing budget binding fails closed', async () => {
  const {env,send,stats} = fixture();
  delete env.MONTHLY_QUOTA;
  assert.equal((await send()).status,503);
  assert.equal(stats.runs,0);
});

test('ocr-translate accepts auto source language and validates target', async () => {
  const {env} = fixture();
  const makeReq = (body) => new Request('https://example.invalid/v1/ocr-translate', {
    method: 'POST',
    headers: {'Content-Type': 'application/json', 'X-App-Token': env.APP_API_TOKEN},
    body: JSON.stringify(body),
  });
  const missingImg = await worker.fetch(makeReq({from: 'auto', to: 'my', imageBase64: ''}), env, {waitUntil: () => {}});
  assert.equal(missingImg.status, 400);
  assert.equal((await missingImg.json()).error, 'missing_image');

  const badTarget = await worker.fetch(makeReq({from: 'auto', to: 'xx', imageBase64: 'abc'}), env, {waitUntil: () => {}});
  assert.equal(badTarget.status, 400);
  assert.equal((await badTarget.json()).error, 'unsupported_language');
});

test('glossary injects preferred terms into prompt, bypasses shared cache, and validates shape', async () => {
  const {env, send, stats, kv} = fixture();
  let capturedPrompt = '';
  env.AI.run = async (model, args) => {
    stats.runs++;
    if (!model.includes('m2m100')) {
      capturedPrompt = args.messages?.[1]?.content ?? '';
      return {response: 'Today I have OT.'};
    }
    return {translated_text: 'Today I have overtime.'};
  };
  const bad = await send({glossary: [null]});
  assert.equal(bad.status, 400);
  assert.equal(stats.runs, 0);

  const ok = await send({
    text: 'ဒီနေ့ အချိန်ပို ရှိတယ်။',
    glossary: [{source: 'အချိန်ပို\nLine2', target: 'OT\r\nShift'}],
  });
  assert.equal(ok.status, 200);
  assert.equal((await ok.json()).translated, 'Today I have OT.');
  assert.match(capturedPrompt, /အချိန်ပို Line2 => OT Shift/);
  assert.equal(stats.reads, 0);
  assert.equal(kv.size, 0);
});

test('ocr-translate normalizes detectedLang and omits unsupported codes', async () => {
  const {env} = fixture();
  env.GEMINI_API_KEY = 'test-key';
  const originalFetch = globalThis.fetch;
  let mockDetected = 'zh';
  globalThis.fetch = async () => new Response(JSON.stringify({
    candidates: [{
      finishReason: 'STOP',
      content: {
        parts: [{
          text: JSON.stringify({
            extracted: '你好',
            translated: 'မင်္ဂလာပါ',
            detectedLang: mockDetected,
          }),
        }],
      },
    }],
  }), {status: 200, headers: {'Content-Type': 'application/json'}});

  const makeReq = () => new Request('https://example.invalid/v1/ocr-translate', {
    method: 'POST',
    headers: {'Content-Type': 'application/json', 'X-App-Token': env.APP_API_TOKEN},
    body: JSON.stringify({from: 'auto', to: 'my', imageBase64: 'YWJj'}),
  });

  try {
    mockDetected = 'zh';
    const zhRes = await (await worker.fetch(makeReq(), env, {waitUntil: () => {}})).json();
    assert.equal(zhRes.detectedLang, 'zh-Hans');

    mockDetected = 'ko';
    const koRes = await (await worker.fetch(makeReq(), env, {waitUntil: () => {}})).json();
    assert.equal(koRes.detectedLang, undefined);

    mockDetected = 'mixed';
    const mixedRes = await (await worker.fetch(makeReq(), env, {waitUntil: () => {}})).json();
    assert.equal(mixedRes.detectedLang, undefined);
  } finally {
    globalThis.fetch = originalFetch;
  }
});
