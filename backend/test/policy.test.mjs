import { readFileSync } from 'node:fs';
import { warmBurmese } from '../src/burmese.ts';
import { preservesValues, checkCompletion } from '../src/policy.ts';
import test from 'node:test';
import assert from 'node:assert/strict';
import { reserve, MonthlyQuota } from '../src/quota.ts';
import { liveBudget, shareable, identify, bounded } from '../src/policy.ts';

test('shared multilingual quantity and unit cases', () => {
  const url = new URL('../../app/test/values.json', import.meta.url);
  for (const [src, dst, expected] of JSON.parse(readFileSync(url,'utf8'))) {
    assert.equal(preservesValues(src, dst), expected, src + ' -> ' + dst);
  }
});

test('all 7200 directed phrasebook pairs pass the quantity guard', () => {
  const file = new URL('../../app/assets/data/patterns.json', import.meta.url);
  let checked = 0;
  for (const group of JSON.parse(readFileSync(file,'utf8'))) {
    for (const template of group.templates) {
      for (const word of group.words) {
        const [my,...others] = template.map((t,i) => t.replace('@',word[i]));
        for (const foreign of others) {
          assert.ok(preservesValues(my,foreign) && preservesValues(foreign,my), my + ' / ' + foreign);
          checked += 2;
        }
      }
    }
  }
  assert.equal(checked,7200);
});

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
test('bounded live chain protects the final provider and adapts to speech length', () => {
  for (const n of [10, 80, 200]) {
    let left = 6800;
    for (const p of ['gemini','sealion','m2m100']) {
      const ms = liveBudget(p, left, n, false);
      assert.ok(ms <= left);
      if (p === 'm2m100') assert.ok(ms >= 1200);
      left -= ms;
    }
  }
  assert.equal(liveBudget('gemini',6800,30,true),5400);
  assert.equal(liveBudget('m2m100',200,50,false),0);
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
