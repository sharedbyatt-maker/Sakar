import { warmBurmese } from '../src/burmese.ts';
import { preservesValues, checkCompletion } from '../src/policy.ts';
import test from 'node:test';
import assert from 'node:assert/strict';
import { reserve, MonthlyQuota } from '../src/quota.ts';
import { shareable, identify, bounded } from '../src/policy.ts';

test('private contexts never enter shared caches', () => {
  assert.equal(shareable('medical', 0), false);
  assert.equal(shareable('daily', 1), false);
  assert.equal(shareable('work', 0), true);
});
test('script detection declines mixed and numeric text', () => {
  for (const [input, lang] of [['ไทย','th'],['你好','zh-Hans'],['今日は','ja'],
    ['မင်္ဂလာပါ','my'],['Hi','en'],['123',undefined],['Hi ไทย',undefined]]) {
    assert.equal(identify(input),lang);
  }
});
test('provider deadline', async () => {
  await assert.rejects(bounded(new Promise(() => {}), 5), /timeout/);
  assert.equal(await bounded(Promise.resolve(1), 100), 1);
});
test('budget rejects invalid costs and survives object recreation', async () => {
  assert.equal(reserve(2,-1,3),null);
  assert.equal(reserve(0,1,NaN),null);
  const values = new Map();
  const state = {storage:{transaction: fn => fn({get:k=>values.get(k),put:(k,v)=>values.set(k,v)})}};
  const spend = async (kind,cost) => (await new MonthlyQuota(state,
    {MONTHLY_CHAR_LIMIT:'3',MONTHLY_OCR_LIMIT:'1'}).fetch(
      new Request('https://quota.internal',{method:'POST',body:JSON.stringify({kind,cost})}))).status;
  assert.equal(await spend('translate',3),204);
  assert.equal(await spend('translate',1),429);
  assert.equal(await spend('ocr',1),204);
  assert.equal(await spend('ocr',1),429);
});


test('preserve Burmese nouns, amounts, currencies and completion status', () => {
  for (const noun of ['ခရီးသည်။','ကုန်သည်','ဧည့်သည်']) assert.equal(warmBurmese(noun),noun);
  assert.equal(warmBurmese('သူလာသည်။'),'သူလာပါတယ်။');
  assert.ok(preservesValues('၁၅,၀၀၀ ฿', '฿15000'));
  assert.ok(!preservesValues('฿15,000', '฿1500'));
  assert.ok(!preservesValues('฿15,000', '$15000'));
  assert.throws(() => checkCompletion({finishReason:'MAX_TOKENS'}));
});
