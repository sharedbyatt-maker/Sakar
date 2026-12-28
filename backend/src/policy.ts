// Mirror app/lib/core/translation_policy.dart. Both use the same regression corpus.
// Keep units attached to amounts even if the target language changes word order.
const unitAliases: [string, RegExp][] = [
  ["thb", /(?<![a-z@])(?:฿|thb|baht|ဘတ်|บาท|バーツ|泰铢)(?![a-z@])/g],
  ["mmk", /(?<![a-z@])(?:mmk|kyats?|ကျပ်|チャット|缅币|จ๊าต)(?![a-z@])/g],
  ["usd", /(?<![a-z@])(?:us\$|usd|us dollars?|အမေရိကန်ဒေါ်လာ|ดอลลาร์สหรัฐ|米ドル|美元)(?![a-z@])/g],
  ["dollar", /(?<![a-z@])(?:\$|dollars?|ဒေါ်လာ|ดอลลาร์|ドル)(?![a-z@])/g],
  ["jpy", /(?<![a-z@])(?:jpy|yen|ယန်း|เยน|円|日元)(?![a-z@])/g],
  ["cny", /(?<![a-z@])(?:cny|rmb|yuan|ယွမ်|หยวน|元|人民币)(?![a-z@])/g],
  ["ambiguous", /(?<![a-z@])(?:¥|￥)(?![a-z@])/g],
  ["eur", /(?<![a-z@])(?:€|euros?|eur|ယူရို|ยูโร|ユーロ|欧元)(?![a-z@])/g],
  ["gbp", /(?<![a-z@])(?:£|gbp|pounds?|ပေါင်စတာလင်|ปอนด์|ポンド|英镑)(?![a-z@])/g],
  ["kg", /(?<![a-z@])(?:kg|kilograms?|ကီလိုဂရမ်|กิโลกรัม|公斤|キログラム)(?![a-z@])/g],
  ["km", /(?<![a-z@])(?:km|kilomet(?:er|re)s?|ကီလိုမီတာ|กิโลเมตร|公里|キロメートル)(?![a-z@])/g],
  ["percent", /(?<![a-z@])(?:%|％|percent|ရာခိုင်နှုန်း|เปอร์เซ็นต์|パーセント)(?![a-z@])/g],
];
const counts = [
  "zero one two three four five six seven eight nine ten",
  "သုည တစ် နှစ် သုံး လေး ငါး ခြောက် ခုနစ် ရှစ် ကိုး တစ်ဆယ်",
  "ศูนย์ หนึ่ง สอง สาม สี่ ห้า หก เจ็ด แปด เก้า สิบ",
  "零 一 二 三 四 五 六 七 八 九 十",
].flatMap(row => row.split(" ").map((word, i) => [word, String(i)] as const));
const countMap = new Map<string,string>([...counts, ["两","2"], ["twice","2"]]);

function readCount(word: string): string {
  if (word.length > 15) return word.split("").map(c => c.charCodeAt(0)).join(" ");
  const factors: Record<string, number> = {"十":10, "百":100, "千":1000};
  let section = 0, total = 0, digit = 0;
  for (const ch of word) {
    const factor = factors[ch];
    if (ch === "万") {
      section += (total + digit || 1) * 10000;
      total = digit = 0;
    } else if (factor) {
      total += (digit || 1) * factor;
      digit = 0;
    } else {
      digit = digit * 10 + Number(countMap.get(ch) ?? 0);
    }
  }
  return String(section + total + digit);
}

const places: Record<string,number> = {"hundred":2,"thousand":3,"million":6,"ရာ":2,"ထောင်":3,"သောင်း":4,"သိန်း":5,"သန်း":6,"ร้อย":2,"พัน":3,"หมื่น":4,"แสน":5,"ล้าน":6,"万":4};

function values(input: string): string {
  let s = input.toLowerCase().replace(/@/g," ")
    .replace(/[၀-၉๐-๙０-９]/g, c => String(c.charCodeAt(0) -
      (c >= "０" ? 0xff10 : c >= "၀" ? 0x1040 : 0xe50)))
    .replace(/[−－]/g,"-").replace(/，/g,",").replace(/．/g,".").replace(/：/g,":")
    .replace(/(\d),(?=\d{3}(?:\D|$))/g, "$1")
    .replace(/(?<!\d)(?:\+?\d{1,4}[ -])?\d{2,4}[ -]\d{3,4}[ -]\d{3,4}(?!\d)/g, n => n.replace(/[ -]/g,""))
    .replace(/(\d{1,2})[時时](\d{1,2})分/g, (_, h, m) => h + ":" + m.padStart(2, "0"))
    .replace(/(\d{4})年(\d{1,2})月(\d{1,2})日/g, (_, y, m, d) => y + "-" + m.padStart(2,"0") + "-" + d.padStart(2,"0"))
    .replace(/(?<![\d.零〇一二两三四五六七八九十百千万])[零〇一二两三四五六七八九十百千万]+(?=人|名|个|回|次|円|元|つ|冊|枚|個|日元|人民币|美元|泰铢|公斤|公里)/g, readCount)
    .replace(/\b(?:zero|one(?=\s+(?:hundred|thousand|million|person|time|item|baht|dollar|yen|kyat|kilogram)\b)|(?<![\s\S])one(?=[.!?]?$)|two|three|four|five|six|seven|eight|nine|ten|twice)\b|(?<!ဆယ့်)(?:တစ်(?=ရာ(?!ခိုင်)|ထောင်|သောင်း|သိန်း|သန်း|ဘတ်|ဒေါ်လာ|ကျပ်)|(?:သုည|နှစ်|သုံး|လေး|ငါး|ခြောက်|ခုနစ်|ရှစ်|ကိုး|တစ်ဆယ်)(?=ရာ(?!ခိုင်)|ထောင်|သောင်း|သိန်း|သန်း|ခါ|ခု|ယောက်|ကြိမ်|ဦး|ဘတ်|ဒေါ်လာ|ကျပ်))|(?<!สิบ)(?<!ร้อย)(?<!พัน)(?:ศูนย์|หนึ่ง|สอง|สาม|สี่|ห้า|หก|เจ็ด|แปด|เก้า|สิบ)(?=ร้อย|พัน|หมื่น|แสน|ล้าน|ครั้ง|คน|อัน|บาท|ชิ้น|ดอลลาร์)/g, word => countMap.get(word) ?? word);
  // Shift decimal places as text so monetary values never use floating point.
  s = s.replace(/(?<![\d.])(\d+)(?:\.(\d+))?\s*(hundred\b|thousand\b|million\b|ရာ(?!ခိုင်)|ထောင်|သောင်း|သိန်း|သန်း|ร้อย|พัน|หมื่น|แสน|ล้าน|万)/g, (_, whole, fraction = "", unit) => {
    const n = places[unit];
    const digits = whole + fraction.padEnd(n, "0");
    const point = whole.length + n;
    return digits.slice(0, point).replace(/^0+(?=\d)/,"") + (digits.length > point ? "." + digits.slice(point) : "");
  });
  for (const [name, re] of unitAliases) s = s.replace(re, "@" + name + "@");
  s = s.replace(/-\s*(@[a-z]+@)\s*(?=\d)/g, "$1-");
  const plain: string[] = [];
  const tokens: string[] = [];
  for (const m of s.matchAll(/(?:@([a-z]+)@\s*)?(-?(?:\d{1,4}[:\/.-]\d{1,2}[:\/.-]\d{1,4}|\d{1,2}:\d{2}|\d+(?:\.\d+)?))(?:\s*@([a-z]+)@)?/g)) {
    const amount = m[2].replace(/(\.\d*?)0+$/, "$1").replace(/\.$/, "");
    if (!m[1] && !m[3]) {
      plain.push(amount);
      continue;
    }
    tokens.push([m[1] || m[3] || "", amount, m[1] && m[3] && m[1] !== m[3] ? m[3] : ""].join("|"));
  }
  return plain.join(",") + ":" + tokens.sort().join(";");
}

export function preservesValues(source: string, output: string) {
  if (!output.trim()) return false;
  const a = values(source), b = values(output);
  if (a === b) return true;
  // An indefinite classifier can mean "a" in natural speech. Never drop an
  // explicit digit, a standalone count or a unit-bound quantity.
  const article = /(?:တစ်ခု|တစ်ခါ|တစ်ယောက်|တစ်ကြိမ်|တစ်ဦး|一个|一つ|หนึ่งอัน)/;
  const digit = /[0-9၀-၉๐-๙０-９]/;
  return ((a === ":" && b === "1:") || (b === ":" && a === "1:")) &&
    (article.test(source) || article.test(output)) &&
    !digit.test(source) && !digit.test(output);
}

export function checkCompletion(candidate?: {finishReason?: string}) {
  if (candidate?.finishReason && candidate.finishReason !== "STOP") {
    throw new Error("incomplete_translation");
  }
}

export function shareable(context: string, turns: number): boolean {
  return context !== "medical" && turns === 0;
}

export function identify(text: string): string | undefined {
  const patterns: Record<string, RegExp> = {
    th: /[\u0e01-\u0e4e]/, my: /[\u1000-\u102a]/, ja: /[\u3041-\u30ff]/,
    "zh-Hans": /[\u3400-\u9fff]/, en: /[a-zA-Z]/,
  };
  const hits = Object.keys(patterns).filter(k => patterns[k].test(text));
  const unique = hits.filter(k => k !== "zh-Hans" || !hits.includes("ja"));
  return unique.length === 1 ? unique[0] : undefined;
}

// Leave time for the Worker proxy, app transport and the last fallback.
export function liveBudget(provider: string, remaining: number, chars: number, phonetics: boolean) {
  if (remaining < 400) return 0;
  if (provider === "m2m100") return Math.min(remaining, 2500);
  if (provider === "sealion") return remaining < 2800 ? 0 : Math.min(3500, remaining - 1200);
  const primary = provider === "azure" ? 2600 : chars > 140 || phonetics ? 5400 : chars > 45 ? 4200 : 3200;
  return Math.max(0, Math.min(primary, remaining - 1200));
}

export async function bounded<T>(task: Promise<T>, ms: number): Promise<T> {
  let timer: ReturnType<typeof setTimeout> | undefined;
  try {
    return await Promise.race([task, new Promise<never>((_, reject) => {
      timer = setTimeout(() => reject(new Error("provider timeout")), ms);
    })]);
  } finally {
    if (timer !== undefined) clearTimeout(timer);
  }
}
