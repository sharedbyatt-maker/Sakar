import { checkBudget } from "./quota";
export { MonthlyQuota } from "./quota";
import { liveBudget, bounded, identify, shareable, checkCompletion, preservesValues } from "./policy";
import { normalizeMyanmar, warmBurmese } from "./burmese";

interface AiBinding {
  run(model: string, input: Record<string, unknown>): Promise<unknown>;
}

export interface Env {
  TRANSLATE_CACHE: KVNamespace;
  AI: AiBinding;
  GEMINI_API_KEY?: string;
  GEMINI_MODEL?: string;
  AZURE_TRANSLATOR_KEY?: string;
  AZURE_TRANSLATOR_REGION?: string;
  APP_API_TOKEN: string;
  MONTHLY_CHAR_LIMIT: string;
  MONTHLY_OCR_LIMIT: string;
  MONTHLY_UNDERSTAND_LIMIT: string;
  MONTHLY_QUOTA: DurableObjectNamespace;
  RATE_LIMIT_PER_MIN: string;
  DAILY_IP_CHAR_LIMIT: string;
  MAX_TEXT_LENGTH: string;
}

type Provider = "azure" | "gemini" | "sealion" | "m2m100";

const SUPPORTED_LANGS = new Set(["my", "en", "th", "ja", "zh-Hans"]);
const LANG_NAMES: Record<string, string> = {
  my: "Myanmar (Burmese)",
  en: "English",
  th: "Thai",
  ja: "Japanese",
  "zh-Hans": "Simplified Chinese",
};

const PRIMARY_CACHE_TTL_SECONDS = 60 * 60 * 24 * 90; // 90 days
const FALLBACK_CACHE_TTL_SECONDS = 60 * 10; // 10 minutes so primary provider recovers quickly
const EDGE_CACHE_TTL_SECONDS = 60 * 60 * 24 * 7; // 7 days in Cloudflare Edge Cache
const MAX_BODY_BYTES = 12288;
const MAX_OCR_BODY_BYTES = 3 * 1024 * 1024; // 3 MB base64 image payload
const DEFAULT_GEMINI_MODEL = "gemini-3.5-flash-lite";
const SEALION_MODEL = "@cf/aisingapore/gemma-sea-lion-v4-27b-it";
const M2M100_MODEL = "@cf/meta/m2m100-1.2b";

const SYSTEM_INSTRUCTION =
  "You are a fast, accurate everyday spoken conversation translator for Myanmar (my), English (en), Thai (th), Japanese (ja), and Simplified Chinese (zh). Preserve all numbers, units, currencies, dates, addresses and names. Translate naturally for spoken dialogue. Return ONLY the translated text with no quotes, markdown, notes, or explanations.";

const PRIVACY_POLICY_HTML = `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Sakar Privacy Policy</title>
  <style>
    :root { color-scheme: dark; }
    body {
      margin: 0;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", "Noto Sans Myanmar", sans-serif;
      background: #091418;
      color: #e2e8f0;
      line-height: 1.65;
    }
    main {
      max-width: 760px;
      margin: 0 auto;
      padding: 36px 20px 64px;
    }
    h1 { color: #2dd4bf; font-size: 28px; margin-bottom: 6px; }
    h2 { color: #f8fafc; font-size: 18px; margin-top: 28px; border-bottom: 1px solid rgba(255,255,255,0.08); padding-bottom: 6px; }
    p, li { color: #cbd5e1; font-size: 15px; }
    .meta { color: #94a3b8; font-size: 13px; margin-bottom: 24px; }
    .card {
      background: #102026;
      border: 1px solid rgba(255,255,255,0.08);
      border-radius: 14px;
      padding: 16px 18px;
      margin-top: 16px;
    }
    a { color: #2dd4bf; }
  </style>
</head>
<body>
  <main>
    <h1>Sakar — Privacy Policy</h1>
    <p class="meta">Package: <code>com.sharedbyatt.sakar</code> · Developer: SharedByAtt · Effective Date: December 25, 2026</p>

    <div class="card">
      <p><strong>Summary (မြန်မာ):</strong> Sakar သည် အကောင့်ဖွင့်ရန် မလိုအပ်ပါ။ မိုက်ခရိုဖုန်းနှင့် ကင်မရာကို သင်နှိပ်သုံးသည့်အချိန်မှသာ ခွင့်ပြုချက်ယူပြီး အသံနှင့် ဓာတ်ပုံများကို ဆာဗာပေါ် သိမ်းဆည်းမထားပါ။ အမည်မဖော်ပြထားသော ဘာသာပြန်စာသား cache ကို Cloudflare တွင် အများဆုံး ရက် ၉၀ (Edge/fallback cache တွင် ၇ ရက်) သာ သိမ်းဆည်းပြီး အလိုအလျောက် ဖျက်ပေးပါသည်။ ကြော်ငြာပြသရန် Google AdMob ကို အသုံးပြုထားပါသည်။ Data ဖျက်ပေးရန် သို့မဟုတ် မေးမြန်းလိုပါက <a href="mailto:bangkokboss231@gmail.com">bangkokboss231@gmail.com</a> သို့ အီးမေးလ်ပို့နိုင်ပါသည်။</p>
    </div>

    <h2>1. Overview</h2>
    <p>Sakar is a voice, text, and camera translation app supporting Myanmar, English, Thai, Japanese, and Chinese. You do not need to create an account or provide your name, phone number, or email to use Sakar.</p>

    <h2>2. Microphone &amp; Speech Recognition (RECORD_AUDIO)</h2>
    <ul>
      <li>The microphone is activated strictly on demand when you tap a speak or LIVE button.</li>
      <li>When using Offline Burmese Speech Recognition, audio is processed entirely on your device and discarded immediately after transcription.</li>
      <li>When online system speech recognition is used (e.g., Google Speech Services on Android), audio is processed according to the OS speech provider's privacy terms. Sakar does not record, store, or sell your voice audio on its servers.</li>
    </ul>

    <h2>3. Camera &amp; Images (CAMERA)</h2>
    <ul>
      <li>The camera or photo picker is opened only when you choose to scan text.</li>
      <li>English, Japanese, and Chinese text recognition runs on your device via Google ML Kit.</li>
      <li>Images submitted for cloud Vision OCR (e.g., Thai or Myanmar) are sent encrypted over HTTPS to Google Gemini Vision, processed transiently to extract and translate text, and are not stored permanently by Sakar.</li>
    </ul>

    <h2>4. Text Translation &amp; Third-Party Service Providers</h2>
    <p>Sakar relies on the following third-party providers to deliver core functionality:</p>
    <ul>
      <li><strong>Google Gemini API:</strong> Cloud text translation, AI explanations, and transient Vision OCR for Thai and Myanmar text extraction.</li>
      <li><strong>Cloudflare (Workers, KV, Workers AI, and R2):</strong> HTTPS API proxy, rate limiting, fallback AI translation models (Workers AI), anonymous translation caching (Edge/KV), and hosting optional downloadable offline voice/translation packs (R2).</li>
      <li><strong>Google Speech Services &amp; Google ML Kit:</strong> OS-level speech recognition when online/system mic is active, plus on-device text recognition and translation for supported languages (EN/JP/CN).</li>
      <li><strong>Google AdMob (Google Mobile Ads SDK):</strong> Serving and measuring ads in accordance with <a href="https://policies.google.com/privacy" rel="noopener noreferrer">Google's Privacy Policy</a>.</li>
    </ul>
    <p>If you download the optional Offline Translation Pack and enable Offline Mode in Settings, Sakar uses local translation and disables cloud image analysis, explanations and system speech fallback. Ads and explicit downloads can still use the network. Private mode also skips new translation history and cache writes. Online live translation sends up to three recent turns for continuity. Medical and contextual requests bypass shared translation caches.</p>

    <h2>5. Data Retention</h2>
    <ul>
      <li><strong>Voice Audio &amp; Camera Images:</strong> Ephemeral (0 days) — processed transiently only and never stored on Sakar's servers.</li>
      <li><strong>Anonymous Translation Text Cache:</strong> Cached without personal identity or user identifiers to improve speed and reliability — up to <strong>7 days</strong> in Cloudflare Edge/fallback cache and up to <strong>90 days</strong> in Cloudflare KV cache, after which entries automatically expire.</li>
      <li><strong>Local Device Data:</strong> Translation history, preferences, and optional downloaded offline packs are stored solely on your device until you clear them in Settings or uninstall the app.</li>
    </ul>

    <h2>6. Local On-Device Storage</h2>
    <p>Translation history, app preferences, and optional downloaded offline voice/translation packs are stored locally on your device. You can clear cached data anytime in Settings or remove all local data by uninstalling the app.</p>

    <h2>7. Advertising (Google AdMob)</h2>
    <p>Sakar displays ads using the Google Mobile Ads SDK (AdMob: Banner, Interstitial, App Open, and Rewarded ads). AdMob may collect device identifiers (such as the Advertising ID), coarse location/IP information, app interaction metrics, and diagnostics to serve and measure ads in accordance with <a href="https://policies.google.com/privacy" rel="noopener noreferrer">Google's Privacy Policy</a>.</p>

    <h2>8. Data Deletion &amp; Privacy Requests</h2>
    <p>Sakar does not require account creation and does not store personal user profiles on its servers.</p>
    <ul>
      <li><strong>On-device data:</strong> Clear cached translations anytime via <strong>Settings → Cache ရှင်းမည်</strong>, or uninstall Sakar to remove all local history, preferences, and downloaded offline packs.</li>
      <li><strong>Email Data Deletion Request:</strong> If you would like to request deletion of any data or submit a privacy inquiry, email <a href="mailto:bangkokboss231@gmail.com?subject=Data%20Deletion%20Request%20-%20Sakar">bangkokboss231@gmail.com</a> with the subject <code>Data Deletion Request - Sakar</code>. We will respond and process valid requests within 7 business days.</li>
    </ul>

    <h2>9. Children's Privacy</h2>
    <p>Sakar is not directed to children under the age of 13 and does not knowingly collect personal information from children.</p>

    <h2>10. Changes &amp; Contact</h2>
    <p>We may update this Privacy Policy from time to time and will post any changes on this page. For questions, data deletion requests, or support, please contact us at:</p>
    <ul>
      <li>Email: <a href="mailto:bangkokboss231@gmail.com">bangkokboss231@gmail.com</a></li>
      <li>Support: <a href="https://github.com/sharedbyatt-maker/Sakar/issues" rel="noopener noreferrer">github.com/sharedbyatt-maker/Sakar/issues</a></li>
    </ul>
  </main>
</body>
</html>`;

// Isolate-local in-memory rate-limit & daily IP char maps (0 KV writes).
const rateLimitMap = new Map<string, { bucket: number; count: number }>();
const dailyIpCharMap = new Map<string, { day: string; chars: number }>();
const MAX_MAP_SIZE = 2000;

interface TranslateRequest {
  text?: string;
  from?: string;
  to?: string;
  context?: string;
  tone?: string;
  speakerGender?: string;
  includePronunciation?: boolean;
  spokenBurmese?: boolean;
  live?: boolean;
  recentTurns?: Array<{ source?: string; translated?: string }>;
  glossary?: Array<{ source?: string; target?: string }>;
}

interface UnderstandRequest {
  text?: string;
  context?: string;
}

interface OcrTranslateRequest {
  imageBase64?: string;
  mimeType?: string;
  from?: string;
  to?: string;
}

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
      "X-Content-Type-Options": "nosniff",
      "X-Frame-Options": "DENY",
    },
  });
}

function timingSafeEqual(a: string, b: string): boolean {
  const enc = new TextEncoder();
  const aBytes = enc.encode(a);
  const bBytes = enc.encode(b);
  if (aBytes.length !== bBytes.length) return false;
  let diff = 0;
  for (let i = 0; i < aBytes.length; i++) {
    diff |= aBytes[i] ^ bBytes[i];
  }
  return diff === 0;
}

async function sha256Hex(input: string): Promise<string> {
  const bytes = new TextEncoder().encode(input);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function currentDayStamp(): string {
  const now = new Date();
  const y = now.getUTCFullYear();
  const m = String(now.getUTCMonth() + 1).padStart(2, "0");
  const d = String(now.getUTCDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

function checkAndIncrementRateLimit(ip: string, limit: number): boolean {
  const bucket = Math.floor(Date.now() / 60000);
  if (rateLimitMap.size > MAX_MAP_SIZE) {
    for (const [k, v] of rateLimitMap) {
      if (v.bucket !== bucket) rateLimitMap.delete(k);
    }
  }
  const entry = rateLimitMap.get(ip);
  const count = entry && entry.bucket === bucket ? entry.count : 0;
  if (count >= limit) return false;
  rateLimitMap.set(ip, { bucket, count: count + 1 });
  return true;
}

function checkAndAddDailyIpChars(ip: string, chars: number, limit: number): boolean {
  const day = currentDayStamp();
  if (dailyIpCharMap.size > MAX_MAP_SIZE) {
    for (const [k, v] of dailyIpCharMap) {
      if (v.day !== day) dailyIpCharMap.delete(k);
    }
  }
  const entry = dailyIpCharMap.get(ip);
  const used = entry && entry.day === day ? entry.chars : 0;
  if (used + chars > limit) return false;
  dailyIpCharMap.set(ip, { day, chars: used + chars });
  return true;
}

function mapLangCode(code: string): string {
  if (code === "zh" || code === "zh-CN") return "zh-Hans";
  if (code === "jp") return "ja";
  return code;
}

function normalizeDetectedLang(raw?: string): string | undefined {
  const trimmed = (raw ?? "").trim();
  if (!trimmed) return undefined;
  const lower = trimmed.toLowerCase();
  const mapped = mapLangCode(
    lower === "zh-hans" ? "zh-Hans" : lower === "zh-cn" ? "zh-CN" : lower
  );
  return SUPPORTED_LANGS.has(mapped) ? mapped : undefined;
}

function toWorkersAiLang(code: string): string {
  return code === "zh-Hans" ? "zh" : code;
}

function primaryProvider(env: Env): Provider {
  if (env.AZURE_TRANSLATOR_KEY) return "azure";
  if (env.GEMINI_API_KEY) return "gemini";
  return "sealion";
}

function stripOuterQuotes(text: string): string {
  const trimmed = text.trim();
  if (
    (trimmed.startsWith('"') && trimmed.endsWith('"')) ||
    (trimmed.startsWith("'") && trimmed.endsWith("'"))
  ) {
    return trimmed.slice(1, -1).trim();
  }
  return trimmed;
}

function contextInstruction(context: string): string {
  switch (context) {
    case "medical":
      return "Preserve doses, units, symptoms, dates and negations exactly. Do not diagnose. Use accurate, clear medical and hospital terminology suitable for talking with doctors, nurses, and pharmacies.";
    case "worker":
      return "Use simple language for workers and supervisors in the requested languages. Preserve shift times, pay rates, overtime, safety warnings, document names and negations exactly. Do not add advice.";
    case "work":
      return "Use polite, clear, respectful workplace and business language suitable for talking with employers, colleagues, and customers.";
    default:
      return "Translate naturally for everyday spoken conversation.";
  }
}

function languageRule(to: string) {
  const style: Record<string,string> = {
    en: "Preserve tense, number, pronouns and modality.",
    th: "Respect Thai politeness and distinguish questions from statements.",
    ja: "Use consistent Japanese register, preserve implied subjects without inventing them.",
    "zh-Hans": "Use Simplified Chinese and appropriate measure words.",
    my: "Use natural Burmese word order and preserve negative verb endings.",
  };
  return "Preserve negation, speaker, intent, questions, degree of certainty, digit strings and currency symbols exactly. Never convert units. " + (style[to] ?? "");
}

function toneInstruction(tone: string, speakerGender: string, to: string): string {
  const isCasual = tone === "casual";
  if (to === "th") {
    if (isCasual) {
      return "Use friendly, casual Thai suitable for friends or peers.";
    }
    const particle = speakerGender === "female" ? "คะ in questions or ค่ะ in statements (female polite particle)" : "ครับ (male polite particle)";
    return `Use polite, respectful Thai suitable for elders, bosses, or customers, ending naturally with ${particle}.`;
  }
  if (to === "ja") {
    return isCasual
      ? "Use friendly, casual Japanese (タメ口) suitable for close friends."
      : "Use polite Japanese (です/ます or 敬語) suitable for workplaces, bosses, and strangers.";
  }
  return isCasual
    ? "Use friendly, casual everyday spoken tone."
    : "Use polite, respectful tone suitable for bosses, elders, or formal situations.";
}

async function understandWithGemini(
  env: Env,
  text: string,
  context: string
): Promise<{
  summary: string;
  actions: string[];
  deadline: string;
  warnings: string[];
  disclaimer: string;
}> {
  if (!env.GEMINI_API_KEY) {
    throw new Error("gemini_key_missing");
  }
  const model = (env.GEMINI_MODEL || DEFAULT_GEMINI_MODEL).trim();
  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;
  const prompt =
    `You are Sakar, a helpful AI communication assistant for Myanmar users. ` +
    `Analyze the following message/document (context: ${context}) and explain it clearly in natural, easy-to-understand spoken Burmese (Myanmar). ` +
    `Return ONLY valid JSON with no markdown fences in this exact schema: ` +
    `{"summary":"...","actions":["..."],"deadline":"...","warnings":["..."],"disclaimer":"..."}. ` +
    `Rules: "summary" = 1-2 sentence plain Burmese summary of what it means; "actions" = list of concrete things the user needs to do (empty array if none); ` +
    `"deadline" = any date/time/deadline mentioned in Burmese (or "" if none); "warnings" = important cautions, fees, rules, or risks (empty array if none); ` +
    `"disclaimer" = if medical or legal/contract/immigration related, include a brief Burmese safety note advising to verify with a doctor/lawyer/official, otherwise "".\n\nText:\n${text}`;

  const res = await fetch(endpoint, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "x-goog-api-key": env.GEMINI_API_KEY,
    },
    body: JSON.stringify({
      contents: [{ role: "user", parts: [{ text: prompt }] }],
      generationConfig: {
        temperature: 0.2,
        maxOutputTokens: 4096,
        responseMimeType: "application/json",
      },
    }),
    signal: AbortSignal.timeout(12000),
  });

  if (!res.ok) {
    throw new Error(`gemini_understand_http_${res.status}`);
  }

  const data = (await res.json()) as {
    candidates?: Array<{ finishReason?: string; content?: { parts?: Array<{ text?: string }> } }>;
  };
  checkCompletion(data?.candidates?.[0]);
  const raw =
    data?.candidates?.[0]?.content?.parts
      ?.map((p) => p.text ?? "")
      .join("")
      .trim() ?? "";
  const cleanedJson = raw
    .replace(/^```json\s*/i, "")
    .replace(/^```\s*/i, "")
    .replace(/\s*```$/i, "")
    .trim();
  const parsed = JSON.parse(cleanedJson) as {
    summary?: string;
    actions?: string[];
    deadline?: string;
    warnings?: string[];
    disclaimer?: string;
  };
  return {
    summary: warmBurmese(normalizeMyanmar((parsed.summary ?? "").trim())),
    actions: Array.isArray(parsed.actions)
      ? parsed.actions.map((a) => warmBurmese(normalizeMyanmar(String(a).trim()))).filter(Boolean)
      : [],
    deadline: (parsed.deadline ?? "").trim(),
    warnings: Array.isArray(parsed.warnings)
      ? parsed.warnings.map((w) => warmBurmese(normalizeMyanmar(String(w).trim()))).filter(Boolean)
      : [],
    disclaimer: (parsed.disclaimer ?? "").trim(),
  };
}

async function translateWithGemini(
  env: Env,
  text: string,
  from: string,
  to: string,
  context: string,
  tone: string,
  speakerGender: string,
  includePronunciation: boolean,
  spokenBurmese: boolean,
  recentTurns: Array<{ source?: string; translated?: string }>,
  budget = 0,
  glossary: Array<{ source: string; target: string }> = []
): Promise<{ translated: string; pronunciation?: string; detectedLang?: string }> {
  const model = (env.GEMINI_MODEL || DEFAULT_GEMINI_MODEL).trim();
  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;
  const ctxRule = contextInstruction(context) + ' ' + languageRule(to);
  const toneRule = toneInstruction(tone, speakerGender, to);
  const burmeseStyleRule =
    to === "my" && !spokenBurmese
      ? " Use formal written Burmese endings (သည်/ပါသည်/မည်) rather than casual spoken endings."
      : "";
  const fromDesc = from === "auto" ? "the detected language" : (LANG_NAMES[from] ?? from);
  const toDesc = LANG_NAMES[to] ?? to;
  const historyBlock =
    recentTurns.length > 0
      ? `Recent conversation context (for continuity only, do NOT translate these):\n` +
        recentTurns
          .slice(-3)
          .map((t) => `- ${t.source ?? ""} => ${t.translated ?? ""}`)
          .join("\n") +
        `\n\n`
      : "";
  const glossaryBlock =
    glossary.length > 0
      ? `Preferred terminology glossary (use these exact translations whenever the terms appear):\n` +
        glossary.map((g) => `- ${g.source} => ${g.target}`).join("\n") +
        `\n\n`
      : "";

  if (includePronunciation || from === "auto") {
    const pronRule =
      includePronunciation && to === "en"
        ? `Also set "pronunciation" to ONLY a clear, natural, everyday Burmese phonetic reading of the translated English text so a Myanmar speaker can read it aloud easily. ` +
          `STRICT RULES for "pronunciation": use ONLY modern Myanmar script and spaces/punctuation (NEVER use Japanese katakana/hiragana, Chinese characters, archaic Pali letters like ဣ/ဤ/ဥ, or Latin letters), and do NOT repeat the English text after "·". ` +
          `Write natural spoken Burmese phonetics like a native Myanmar teacher (e.g. "How are you? My name is Aung. I live in Bangkok." -> "ဟောင်း အာ ယူ? မိုင်း နိမ်း အစ် အောင်။ အိုင် လစ်ဗ် အင်န် ဘန်ကောက်။").`
        : includePronunciation && to !== "my"
          ? `Also set "pronunciation" to a clear, natural, everyday Burmese phonetic reading of the translated ${toDesc} text followed by " · " and simple Romanization (e.g. "ဆဘိုင်းဒီးမိုင်း · Sa-bai-dee mai"). ` +
            `STRICT RULES: the Burmese phonetic part MUST use ONLY modern Myanmar script (NEVER mix Japanese katakana, Chinese characters, or archaic Pali letters like ဣ).`
          : `Set "pronunciation" to "".`;
    const userPrompt =
      `${ctxRule} ${toneRule}${burmeseStyleRule}\n${historyBlock}${glossaryBlock}` +
      `Translate from ${fromDesc} to ${toDesc}. ${pronRule} ` +
      `Return ONLY valid JSON with no markdown fences: {"translated":"...","pronunciation":"...","detectedLang":"my|en|th|ja|zh-Hans"}.\nText:\n${text}`;

    const res = await fetch(endpoint, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "x-goog-api-key": env.GEMINI_API_KEY ?? "",
      },
      body: JSON.stringify({
        systemInstruction: {
          parts: [{ text: SYSTEM_INSTRUCTION }],
        },
        contents: [
          {
            role: "user",
            parts: [{ text: userPrompt }],
          },
        ],
        generationConfig: {
          temperature: 0.2,
          maxOutputTokens: 4096,
          responseMimeType: "application/json",
        },
      }),
      signal: AbortSignal.timeout(budget || 10000),
    });

    if (!res.ok) {
      throw new Error(`gemini_http_${res.status}`);
    }

    const data = (await res.json()) as {
      candidates?: Array<{ finishReason?: string;
        content?: { parts?: Array<{ text?: string }> };
      }>;
    };
    checkCompletion(data?.candidates?.[0]);
    const raw =
      data?.candidates?.[0]?.content?.parts
        ?.map((p) => p.text ?? "")
        .join("")
        .trim() ?? "";
    const cleanedJson = raw
      .replace(/^```json\s*/i, "")
      .replace(/^```\s*/i, "")
      .replace(/\s*```$/i, "")
      .trim();
    const parsed = JSON.parse(cleanedJson) as {
      translated?: string;
      pronunciation?: string;
      detectedLang?: string;
    };
    return {
      translated: stripOuterQuotes(parsed.translated ?? ""),
      pronunciation: (parsed.pronunciation ?? "").trim() || undefined,
      detectedLang: normalizeDetectedLang(parsed.detectedLang),
    };
  }

  const userPrompt = `${ctxRule} ${toneRule}${burmeseStyleRule}\n${historyBlock}${glossaryBlock}Translate from ${fromDesc} to ${toDesc}:\n${text}`;

  const res = await fetch(endpoint, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "x-goog-api-key": env.GEMINI_API_KEY ?? "",
    },
    body: JSON.stringify({
      systemInstruction: {
        parts: [{ text: SYSTEM_INSTRUCTION }],
      },
      contents: [
        {
          role: "user",
          parts: [{ text: userPrompt }],
        },
      ],
      generationConfig: {
        temperature: 0.2,
        maxOutputTokens: 4096,
      },
    }),
    signal: AbortSignal.timeout(budget || 8000),
  });

  if (!res.ok) {
    throw new Error(`gemini_http_${res.status}`);
  }

  const data = (await res.json()) as {
    candidates?: Array<{ finishReason?: string;
      content?: { parts?: Array<{ text?: string }> };
    }>;
  };
  checkCompletion(data?.candidates?.[0]);
  const raw =
    data?.candidates?.[0]?.content?.parts
      ?.map((p) => p.text ?? "")
      .join("")
      .trim() ?? "";
  return { translated: stripOuterQuotes(raw) };
}

async function ocrAndTranslateWithGemini(
  env: Env,
  imageBase64: string,
  mimeType: string,
  from: string,
  to: string
): Promise<{ extracted: string; translated: string; detectedLang?: string }> {
  if (!env.GEMINI_API_KEY) {
    throw new Error("gemini_key_missing");
  }
  const model = (env.GEMINI_MODEL || DEFAULT_GEMINI_MODEL).trim();
  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;
  const targetName = LANG_NAMES[to] ?? to;
  const prompt =
    from === "auto"
      ? `Detect the language(s) of all readable text in this image (such as Thai, English, Japanese, Chinese, Myanmar, or mixed text). ` +
        `Extract all readable text accurately, preserving numbers, prices, currencies, dates, and units, and translate it naturally into ${targetName} for everyday understanding. ` +
        `Return ONLY valid JSON in this exact format with no markdown fences: {"extracted":"...","translated":"...","detectedLang":"my|en|th|ja|zh-Hans"}. ` +
        `If no readable text is found, return {"extracted":"","translated":"","detectedLang":""}.`
      : `Extract all readable ${LANG_NAMES[from] ?? from} text from this image and translate it naturally into ${targetName} for everyday understanding. ` +
        `Return ONLY valid JSON in this exact format with no markdown fences: {"extracted":"...","translated":"...","detectedLang":"${from}"}. ` +
        `If no readable text is found, return {"extracted":"","translated":"","detectedLang":""}.`;

  const res = await fetch(endpoint, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "x-goog-api-key": env.GEMINI_API_KEY,
    },
    body: JSON.stringify({
      contents: [
        {
          role: "user",
          parts: [
            { text: prompt },
            {
              inlineData: {
                mimeType,
                data: imageBase64,
              },
            },
          ],
        },
      ],
      generationConfig: {
        temperature: 0.1,
        maxOutputTokens: 4096,
        responseMimeType: "application/json",
      },
    }),
    signal: AbortSignal.timeout(15000),
  });

  if (!res.ok) {
    throw new Error(`gemini_vision_http_${res.status}`);
  }

  const data = (await res.json()) as {
    candidates?: Array<{ finishReason?: string;
      content?: { parts?: Array<{ text?: string }> };
    }>;
  };
  checkCompletion(data?.candidates?.[0]);
  const raw =
    data?.candidates?.[0]?.content?.parts
      ?.map((p) => p.text ?? "")
      .join("")
      .trim() ?? "";

  const cleanedJson = raw
    .replace(/^```json\s*/i, "")
    .replace(/^```\s*/i, "")
    .replace(/\s*```$/i, "")
    .trim();
  const parsed = JSON.parse(cleanedJson) as {
    extracted?: string;
    translated?: string;
    detectedLang?: string;
  };
  return {
    extracted: (parsed.extracted ?? "").trim(),
    translated: (parsed.translated ?? "").trim(),
    detectedLang: normalizeDetectedLang(parsed.detectedLang),
  };
}

async function translateWithSeaLion(
  env: Env,
  text: string,
  from: string,
  to: string,
  rules: string
): Promise<string> {
  const userPrompt = `${rules}\nTranslate from ${LANG_NAMES[from] ?? from} to ${LANG_NAMES[to] ?? to}:\n${text}`;
  const result = (await env.AI.run(SEALION_MODEL, {
    messages: [
      { role: "system", content: SYSTEM_INSTRUCTION },
      { role: "user", content: userPrompt },
    ],
    max_tokens: 1536,
    temperature: 0.2,
  })) as {
    response?: string;
    choices?: Array<{ finish_reason?: string; message?: { content?: string } }>;
  };

  if (result?.choices?.[0]?.finish_reason === "length") throw new Error("incomplete_translation");
  const raw =
    result?.response ??
    result?.choices?.[0]?.message?.content ??
    "";
  return stripOuterQuotes(raw);
}

async function translateWithM2M100(
  env: Env,
  text: string,
  from: string,
  to: string
): Promise<string> {
  const result = (await env.AI.run(M2M100_MODEL, {
    text,
    source_lang: toWorkersAiLang(from),
    target_lang: toWorkersAiLang(to),
  })) as { translated_text?: string };
  return result?.translated_text?.trim() ?? "";
}

async function translateWithAzure(
  env: Env,
  text: string,
  from: string,
  to: string,
  budget = 0
): Promise<string> {
  const endpoint = `https://api.cognitive.microsofttranslator.com/translate?api-version=3.0&from=${encodeURIComponent(from)}&to=${encodeURIComponent(to)}`;
  const headers: Record<string, string> = {
    "Ocp-Apim-Subscription-Key": env.AZURE_TRANSLATOR_KEY ?? "",
    "Content-Type": "application/json",
  };
  if (env.AZURE_TRANSLATOR_REGION) {
    headers["Ocp-Apim-Subscription-Region"] = env.AZURE_TRANSLATOR_REGION;
  }
  const res = await fetch(endpoint, {
    method: "POST",
    headers,
    body: JSON.stringify([{ Text: text }]),
    signal: AbortSignal.timeout(budget || 8000),
  });
  if (!res.ok) throw new Error(`azure_http_${res.status}`);
  const data = (await res.json()) as Array<{
    translations?: Array<{ text?: string }>;
  }>;
  return data?.[0]?.translations?.[0]?.text?.trim() ?? "";
}

async function runTranslationChain(
  env: Env,
  text: string,
  from: string,
  to: string,
  context: string,
  tone: string,
  speakerGender: string,
  includePronunciation: boolean,
  spokenBurmese: boolean,
  recentTurns: Array<{ source?: string; translated?: string }>,
  live = false,
  glossary: Array<{ source: string; target: string }> = []
): Promise<{
  translated: string;
  pronunciation?: string;
  detectedLang?: string;
  provider: Provider;
}> {
  const chain: Provider[] = [];
  if (
    env.GEMINI_API_KEY &&
    (recentTurns.length || includePronunciation || context !== "daily" || from === "auto" || glossary.length)
  ) {
    chain.push("gemini", "sealion", "m2m100");
  } else if (env.AZURE_TRANSLATOR_KEY) {
    chain.push("azure", "sealion", "m2m100");
  } else if (env.GEMINI_API_KEY) {
    chain.push("gemini", "sealion", "m2m100");
  } else {
    chain.push("sealion", "m2m100");
  }

  const glossaryBlock =
    glossary.length > 0
      ? "Preferred terminology glossary (use these exact translations whenever the terms appear):\n" +
        glossary.map((g) => `- ${g.source} => ${g.target}`).join("\n")
      : "";

  const source = from === "auto" ? identify(text) : from;
  const deadline = Date.now() + 6800;
  let mismatch = false;
  for (const provider of chain) {
    if (provider !== "gemini" && (!source || source === to)) continue;
    const started = Date.now();
    const budget = live ? liveBudget(provider, deadline - started, text.length, includePronunciation) : 0;
    if (live && !budget) continue;
    let outcome = "error";
    try {
      if (provider === "gemini") {
        const res = await translateWithGemini(
          env,
          text,
          from,
          to,
          context,
          tone,
          speakerGender,
          includePronunciation,
          spokenBurmese,
          recentTurns,
          budget,
          glossary
        );
        if (preservesValues(text, res.translated)) {
          outcome = "ok";
          return { ...res, provider };
        }
      } else if (provider === "azure") {
        const translated = await translateWithAzure(
          env,
          text,
          source!,
          to, budget
        );
        if (preservesValues(text, translated)) {
          outcome = "ok";
          return { translated, provider, detectedLang: source };
        }
      } else if (provider === "sealion") {
        const translated = await bounded(translateWithSeaLion(env, text, source!, to,
          [contextInstruction(context), languageRule(to), toneInstruction(tone, speakerGender, to),
           recentTurns.length ? "Prior turns for context only: " + JSON.stringify(recentTurns) : "",
           glossaryBlock].filter(Boolean).join(" ")), budget || 3500);
        if (preservesValues(text, translated)) {
          outcome = "ok";
          return { translated, provider, detectedLang: source };
        }
      } else {
        const translated = await bounded(translateWithM2M100(env, text, source!, to), budget || 2500);
        if (preservesValues(text, translated)) {
          outcome = "ok";
          return { translated, provider, detectedLang: source };
        }
      }
      outcome = "rejected";
      mismatch = true;
    } catch (err) {
      if (!live) console.error("Translation provider failed", provider);
    } finally {
      if (live) {
        const elapsed = Date.now() - started;
        if (outcome === "error" && elapsed >= budget) outcome = "timeout";
        // Never log the transcript, pronunciation, API headers or model response.
        if (outcome !== "ok" || Math.random() < 0.05) {
          console.log(JSON.stringify({ provider, from, to, budget, elapsed, outcome }));
        }
      }
    }
  }

  throw new Error(mismatch ? "value_mismatch" : "all_providers_failed");
}

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    const url = new URL(request.url);

    if (request.method === "GET" && url.pathname === "/health") {
      return jsonResponse({
        ok: true,
        service: "sakar-api",
        provider: primaryProvider(env),
      });
    }

    if (
      request.method === "GET" &&
      (url.pathname === "/privacy" ||
        url.pathname === "/privacy/" ||
        url.pathname === "/privacy-policy")
    ) {
      return new Response(PRIVACY_POLICY_HTML, {
        status: 200,
        headers: {
          "Content-Type": "text/html; charset=utf-8",
          "Cache-Control": "public, max-age=3600",
          "X-Content-Type-Options": "nosniff",
        },
      });
    }

    if (request.method === "POST" && url.pathname === "/v1/ocr-translate") {
      // 1. Constant-time App token verification
      const token = request.headers.get("X-App-Token") ?? "";
      if (!env.APP_API_TOKEN || !timingSafeEqual(token, env.APP_API_TOKEN)) {
        return jsonResponse({ error: "unauthorized" }, 401);
      }
      const contentType = request.headers.get("Content-Type") ?? "";
      if (!contentType.toLowerCase().includes("application/json")) {
        return jsonResponse({ error: "unsupported_media_type" }, 415);
      }
      const ip = request.headers.get("CF-Connecting-IP") ?? "unknown";
      const rateLimit = Number(env.RATE_LIMIT_PER_MIN || "30");
      if (!checkAndIncrementRateLimit(ip, rateLimit)) {
        return jsonResponse({ error: "rate_limited" }, 429);
      }
      let rawBody: string;
      try {
        rawBody = await request.text();
      } catch {
        return jsonResponse({ error: "invalid_body" }, 400);
      }
      if (new TextEncoder().encode(rawBody).byteLength > MAX_OCR_BODY_BYTES) {
        return jsonResponse({ error: "payload_too_large" }, 413);
      }
      let payload: OcrTranslateRequest;
      try {
        payload = JSON.parse(rawBody) as OcrTranslateRequest;
      } catch {
        return jsonResponse({ error: "invalid_json" }, 400);
      }
      const rawFrom = (payload.from ?? "").trim();
      const from = !rawFrom || rawFrom === "auto" ? "auto" : mapLangCode(rawFrom);
      const to = mapLangCode((payload.to ?? "").trim());
      if ((from !== "auto" && !SUPPORTED_LANGS.has(from)) || !SUPPORTED_LANGS.has(to)) {
        return jsonResponse({ error: "unsupported_language" }, 400);
      }
      const imageBase64 = (payload.imageBase64 ?? "").trim();
      if (!imageBase64) {
        return jsonResponse({ error: "missing_image" }, 400);
      }
      const denied = await checkBudget(env, "ocr");
      if (denied) return denied;
      const mimeType =
        payload.mimeType === "image/png" ? "image/png" : "image/jpeg";
      try {
        const result = await ocrAndTranslateWithGemini(
          env,
          imageBase64,
          mimeType,
          from,
          to
        );
        let translated = result.translated;
        if (to === "my" && translated) {
          translated = warmBurmese(normalizeMyanmar(translated));
        }
        return jsonResponse({
          extracted: result.extracted,
          translated,
          ...(result.detectedLang ? { detectedLang: result.detectedLang } : {}),
          cached: false,
        });
      } catch (err) {
        console.error("Vision OCR failed:");
        return jsonResponse({ error: "upstream_failed" }, 502);
      }
    }

    if (request.method === "POST" && url.pathname === "/v1/understand") {
      const token = request.headers.get("X-App-Token") ?? "";
      if (!env.APP_API_TOKEN || !timingSafeEqual(token, env.APP_API_TOKEN)) {
        return jsonResponse({ error: "unauthorized" }, 401);
      }
      const contentType = request.headers.get("Content-Type") ?? "";
      if (!contentType.toLowerCase().includes("application/json")) {
        return jsonResponse({ error: "unsupported_media_type" }, 415);
      }
      const ip = request.headers.get("CF-Connecting-IP") ?? "unknown";
      const rateLimit = Number(env.RATE_LIMIT_PER_MIN || "30");
      if (!checkAndIncrementRateLimit(ip, rateLimit)) {
        return jsonResponse({ error: "rate_limited" }, 429);
      }
      let rawBody: string;
      try {
        rawBody = await request.text();
      } catch {
        return jsonResponse({ error: "invalid_body" }, 400);
      }
      if (new TextEncoder().encode(rawBody).byteLength > MAX_BODY_BYTES) {
        return jsonResponse({ error: "payload_too_large" }, 413);
      }
      let payload: UnderstandRequest;
      try {
        payload = JSON.parse(rawBody) as UnderstandRequest;
      } catch {
        return jsonResponse({ error: "invalid_json" }, 400);
      }
      const cleaned = normalizeMyanmar((payload.text ?? "").trim());
      if (!cleaned) {
        return jsonResponse({ error: "missing_text" }, 400);
      }
      const context =
        payload.context === "medical" || payload.context === "work" || payload.context === "worker"
          ? payload.context
          : "daily";
      try {
        const denied = await checkBudget(env, "understand");
        if (denied) return denied;
        const result = await understandWithGemini(env, cleaned, context);
        return jsonResponse(result);
      } catch (err) {
        console.error("Understand failed:");
        return jsonResponse({ error: "upstream_failed" }, 502);
      }
    }

    if (request.method !== "POST" || url.pathname !== "/v1/translate") {
      return jsonResponse({ error: "not_found" }, 404);
    }

    // 1. Constant-time App token verification
    const token = request.headers.get("X-App-Token") ?? "";
    if (!env.APP_API_TOKEN || !timingSafeEqual(token, env.APP_API_TOKEN)) {
      return jsonResponse({ error: "unauthorized" }, 401);
    }

    // 2. Content-Type & body size guard
    const contentType = request.headers.get("Content-Type") ?? "";
    if (!contentType.toLowerCase().includes("application/json")) {
      return jsonResponse({ error: "unsupported_media_type" }, 415);
    }
    const contentLength = Number(request.headers.get("Content-Length") || "0");
    if (contentLength > MAX_BODY_BYTES) {
      return jsonResponse({ error: "payload_too_large" }, 413);
    }

    // 3. Per-IP per-minute rate limit (in-memory per isolate -> 0 KV writes)
    const ip = request.headers.get("CF-Connecting-IP") ?? "unknown";
    const rateLimit = Number(env.RATE_LIMIT_PER_MIN || "30");
    if (!checkAndIncrementRateLimit(ip, rateLimit)) {
      return jsonResponse({ error: "rate_limited" }, 429);
    }

    // 4. Parse & validate payload
    let rawBody: string;
    try {
      rawBody = await request.text();
    } catch {
      return jsonResponse({ error: "invalid_body" }, 400);
    }
    if (new TextEncoder().encode(rawBody).byteLength > MAX_BODY_BYTES) {
      return jsonResponse({ error: "payload_too_large" }, 413);
    }

    let payload: TranslateRequest;
    try {
      payload = JSON.parse(rawBody) as TranslateRequest;
    } catch {
      return jsonResponse({ error: "invalid_json" }, 400);
    }

    if (!payload || typeof payload.text !== "string" ||
        typeof payload.from !== "string" || typeof payload.to !== "string" ||
        (payload.recentTurns !== undefined && (!Array.isArray(payload.recentTurns) ||
         payload.recentTurns.some(t => !t || typeof t.source !== "string" ||
          typeof t.translated !== "string"))) ||
        (payload.glossary !== undefined && (!Array.isArray(payload.glossary) ||
         payload.glossary.some(g => !g || typeof g.source !== "string" ||
          typeof g.target !== "string")))) {
      return jsonResponse({ error: "invalid_body" }, 400);
    }
    const rawFrom = (payload.from ?? "").trim();
    const from = rawFrom === "auto" ? "auto" : mapLangCode(rawFrom);
    const to = mapLangCode((payload.to ?? "").trim());
    if ((from !== "auto" && !SUPPORTED_LANGS.has(from)) || !SUPPORTED_LANGS.has(to)) {
      return jsonResponse({ error: "unsupported_language" }, 400);
    }

    const context =
      payload.context === "medical" || payload.context === "work" || payload.context === "worker"
        ? payload.context
        : "daily";
    const tone = payload.tone === "casual" ? "casual" : "polite";
    const speakerGender = payload.speakerGender === "female" ? "female" : "male";
    const includePronunciation = payload.includePronunciation === true;
    const spokenBurmese = payload.spokenBurmese !== false;
    const recentTurns = Array.isArray(payload.recentTurns)
      ? payload.recentTurns.slice(-3)
      : [];
    const glossary = Array.isArray(payload.glossary)
      ? payload.glossary
          .map((g) => ({
            source: (g.source ?? "").replace(/[\r\n]+/g, " ").trim().slice(0, 80),
            target: (g.target ?? "").replace(/[\r\n]+/g, " ").trim().slice(0, 120),
          }))
          .filter((g) => g.source.length > 0 && g.target.length > 0)
          .slice(0, 20)
      : [];

    const maxLen = Number(env.MAX_TEXT_LENGTH || "2000");
    const cleaned = normalizeMyanmar(payload.text ?? "");
    if (!cleaned) {
      return jsonResponse({ translated: "", cached: true, chars: 0 });
    }
    if (cleaned.length > maxLen) {
      return jsonResponse({ error: "text_too_long", maxLen }, 400);
    }
    if (from === to) {
      return jsonResponse({ translated: cleaned, cached: true, chars: 0 });
    }

    // 5. L1 Cloudflare Edge Cache lookup (0 KV reads, 0 KV writes)
    const pronFlag = includePronunciation && to !== "my" ? "p1" : "p0";
    const spFlag = to === "my" && !spokenBurmese ? "w1" : "s1";
    const hash = await sha256Hex(
      `${from}|${to}|${context}|${tone}|${speakerGender}|${pronFlag}|${spFlag}|${cleaned}`
    );
    const preferred = env.GEMINI_API_KEY && (recentTurns.length || includePronunciation || context !== "daily" || from === "auto" || glossary.length)
      ? "gemini" : primaryProvider(env);
    const preferredKey = `tr:v8:${preferred}:${hash}`;
    const shared = shareable(context, recentTurns.length) && glossary.length === 0;
    const edgeCache = caches.default;
    const preferredEdgeReq = new Request(`https://cache.sakar.internal/${preferredKey}`);

    const edgeHit = shared ? await edgeCache.match(preferredEdgeReq) : null;
    if (edgeHit) {
      const cachedRaw = await edgeHit.text();
      if (cachedRaw) {
        try {
          const parsed = JSON.parse(cachedRaw) as {
            translated: string;
            pronunciation?: string;
            detectedLang?: string;
          };
          return jsonResponse({ ...parsed, cached: true, chars: 0 });
        } catch {
          return jsonResponse({ translated: cachedRaw, cached: true, chars: 0 });
        }
      }
    }

    // 6. L2 Shared KV cache lookup (0 KV writes on hit)
    const cached = shared ? await env.TRANSLATE_CACHE.get(preferredKey) : null;
    if (cached !== null) {
      let parsedFallback = false;
      let parsedBody: Record<string, unknown> | null = null;
      try {
        const parsed = JSON.parse(cached) as {
          translated: string;
          pronunciation?: string;
          detectedLang?: string;
          fallback?: boolean;
        };
        parsedFallback = parsed.fallback === true;
        parsedBody = parsed;
      } catch {
        parsedBody = null;
      }
      const hitEdgeTtl = parsedFallback
        ? FALLBACK_CACHE_TTL_SECONDS
        : EDGE_CACHE_TTL_SECONDS;
      ctx.waitUntil(
        edgeCache.put(
          preferredEdgeReq,
          new Response(cached, {
            headers: { "Cache-Control": `public, max-age=${hitEdgeTtl}` },
          })
        )
      );
      if (parsedBody) {
        return jsonResponse({ ...parsedBody, cached: true, chars: 0 });
      }
      return jsonResponse({ translated: cached, cached: true, chars: 0 });
    }

    // 7. Per-IP daily character budget (in-memory per isolate -> 0 KV writes)
    const dailyIpLimit = Number(env.DAILY_IP_CHAR_LIMIT || "15000");
    if (!checkAndAddDailyIpChars(ip, cleaned.length, dailyIpLimit)) {
      return jsonResponse({ error: "daily_ip_quota_reached" }, 429);
    }

    const denied = await checkBudget(env, "translate", cleaned.length);
    if (denied) return denied;

    // 8. Run 2-tier translation chain
    let translated = "";
    let pronunciation: string | undefined;
    let detectedLang: string | undefined;
    let actualProvider: Provider = preferred;
    try {
      const result = await runTranslationChain(
        env,
        cleaned,
        from,
        to,
        context,
        tone,
        speakerGender,
        includePronunciation,
        spokenBurmese,
        recentTurns,
        payload.live === true,
        glossary
      );
      translated = result.translated;
      pronunciation = result.pronunciation;
      detectedLang = result.detectedLang;
      actualProvider = result.provider;
    } catch (err) {
      if (err instanceof Error && err.message === "value_mismatch") {
        return jsonResponse({ error: "value_mismatch" }, 422);
      }
      console.error("Translation chain failed:");
      return jsonResponse({ error: "upstream_failed" }, 502);
    }

    if (!translated) {
      return jsonResponse({ error: "empty_translation" }, 502);
    }

    if (to === "my") {
      translated = normalizeMyanmar(translated);
      if (spokenBurmese) {
        translated = warmBurmese(translated);
      }
    }

    // 9. Store in Edge Cache + at most ONE KV entry per unique translation
    const isFallback = actualProvider !== preferred;
    const actualKey = preferredKey;
    const actualEdgeReq = new Request(`https://cache.sakar.internal/${actualKey}`);
    const edgeTtl = isFallback
      ? FALLBACK_CACHE_TTL_SECONDS
      : EDGE_CACHE_TTL_SECONDS;
    const kvTtl = isFallback
      ? FALLBACK_CACHE_TTL_SECONDS
      : PRIMARY_CACHE_TTL_SECONDS;
    const cachePayload = JSON.stringify({
      fallback: isFallback,
      translated,
      ...(pronunciation ? { pronunciation } : {}),
      ...(detectedLang ? { detectedLang } : {}),
    });

    if (shared) ctx.waitUntil(
      Promise.all([
        edgeCache.put(
          actualEdgeReq,
          new Response(cachePayload, {
            headers: { "Cache-Control": `public, max-age=${edgeTtl}` },
          })
        ),
        env.TRANSLATE_CACHE.put(actualKey, cachePayload, {
          expirationTtl: kvTtl,
        }),
      ])
    );

    return jsonResponse({
      translated,
      ...(pronunciation ? { pronunciation } : {}),
      ...(detectedLang ? { detectedLang } : {}),
      cached: false,
      fallback: actualProvider !== preferred,
      chars: cleaned.length,
    });
  },
};
