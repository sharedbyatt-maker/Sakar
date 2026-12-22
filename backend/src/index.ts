import { collapseRepetitions, normalizeMyanmar, warmBurmese } from "./burmese";

export interface Env {
  TRANSLATE_CACHE: KVNamespace;
  AZURE_TRANSLATOR_KEY: string;
  AZURE_TRANSLATOR_REGION: string;
  APP_API_TOKEN: string;
  MONTHLY_CHAR_LIMIT: string;
  RATE_LIMIT_PER_MIN: string;
  MAX_TEXT_LENGTH: string;
}

const SUPPORTED_LANGS = new Set(["my", "en", "th", "ja", "zh-Hans"]);
const CACHE_TTL_SECONDS = 60 * 60 * 24 * 90; // 90 days

interface TranslateRequest {
  text?: string;
  from?: string;
  to?: string;
}

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });
}

async function sha256Hex(input: string): Promise<string> {
  const bytes = new TextEncoder().encode(input);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function currentMonthKey(): string {
  const now = new Date();
  const y = now.getUTCFullYear();
  const m = String(now.getUTCMonth() + 1).padStart(2, "0");
  return `quota:chars:${y}-${m}`;
}

function mapLangCode(code: string): string {
  if (code === "zh" || code === "zh-CN") return "zh-Hans";
  if (code === "jp") return "ja";
  return code;
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);

    if (request.method === "GET" && url.pathname === "/health") {
      return jsonResponse({ ok: true, service: "sakar-api" });
    }

    if (request.method !== "POST" || url.pathname !== "/v1/translate") {
      return jsonResponse({ error: "not_found" }, 404);
    }

    // 1. App token verification
    const token = request.headers.get("X-App-Token") ?? "";
    if (!env.APP_API_TOKEN || token !== env.APP_API_TOKEN) {
      return jsonResponse({ error: "unauthorized" }, 401);
    }

    // 2. Per-IP per-minute rate limit (soft protection using KV)
    const ip = request.headers.get("CF-Connecting-IP") ?? "unknown";
    const minuteBucket = Math.floor(Date.now() / 60000);
    const rateKey = `rl:${ip}:${minuteBucket}`;
    const rateLimit = Number(env.RATE_LIMIT_PER_MIN || "30");
    const currentCount = Number((await env.TRANSLATE_CACHE.get(rateKey)) || "0");
    if (currentCount >= rateLimit) {
      return jsonResponse({ error: "rate_limited" }, 429);
    }
    await env.TRANSLATE_CACHE.put(rateKey, String(currentCount + 1), {
      expirationTtl: 120,
    });

    // 3. Parse & validate payload
    let payload: TranslateRequest;
    try {
      payload = (await request.json()) as TranslateRequest;
    } catch {
      return jsonResponse({ error: "invalid_json" }, 400);
    }

    const from = mapLangCode((payload.from ?? "").trim());
    const to = mapLangCode((payload.to ?? "").trim());
    if (!SUPPORTED_LANGS.has(from) || !SUPPORTED_LANGS.has(to)) {
      return jsonResponse({ error: "unsupported_language" }, 400);
    }

    const maxLen = Number(env.MAX_TEXT_LENGTH || "300");
    const cleaned = collapseRepetitions(normalizeMyanmar(payload.text ?? ""));
    if (!cleaned) {
      return jsonResponse({ translated: "", cached: true, chars: 0 });
    }
    if (cleaned.length > maxLen) {
      return jsonResponse({ error: "text_too_long", maxLen }, 400);
    }
    if (from === to) {
      return jsonResponse({ translated: cleaned, cached: true, chars: 0 });
    }

    // 4. Shared KV cache lookup (dramatically reduces Azure F0 quota usage)
    const hash = await sha256Hex(`${from}|${to}|${cleaned.toLowerCase()}`);
    const cacheKey = `tr:v1:${hash}`;
    const cached = await env.TRANSLATE_CACHE.get(cacheKey);
    if (cached !== null) {
      return jsonResponse({ translated: cached, cached: true, chars: 0 });
    }

    // 5. Monthly free-tier circuit breaker (protects against unexpected billing)
    const monthKey = currentMonthKey();
    const monthlyLimit = Number(env.MONTHLY_CHAR_LIMIT || "1900000");
    const usedChars = Number((await env.TRANSLATE_CACHE.get(monthKey)) || "0");
    if (usedChars + cleaned.length > monthlyLimit) {
      return jsonResponse({ error: "monthly_quota_reached" }, 503);
    }

    // 6. Call Azure Translator F0 API
    const endpoint = `https://api.cognitive.microsofttranslator.com/translate?api-version=3.0&from=${encodeURIComponent(from)}&to=${encodeURIComponent(to)}`;
    const azureRes = await fetch(endpoint, {
      method: "POST",
      headers: {
        "Ocp-Apim-Subscription-Key": env.AZURE_TRANSLATOR_KEY,
        "Ocp-Apim-Subscription-Region": env.AZURE_TRANSLATOR_REGION,
        "Content-Type": "application/json",
      },
      body: JSON.stringify([{ Text: cleaned }]),
    });

    if (!azureRes.ok) {
      return jsonResponse(
        { error: "upstream_failed", status: azureRes.status },
        502
      );
    }

    const data = (await azureRes.json()) as Array<{
      translations?: Array<{ text?: string }>;
    }>;
    let translated = data?.[0]?.translations?.[0]?.text?.trim() ?? "";
    if (!translated) {
      return jsonResponse({ error: "empty_translation" }, 502);
    }

    if (to === "my") {
      translated = warmBurmese(normalizeMyanmar(translated));
    }

    // 7. Store in KV cache & update monthly quota counter
    await Promise.all([
      env.TRANSLATE_CACHE.put(cacheKey, translated, {
        expirationTtl: CACHE_TTL_SECONDS,
      }),
      env.TRANSLATE_CACHE.put(monthKey, String(usedChars + cleaned.length), {
        expirationTtl: 60 * 60 * 24 * 35,
      }),
    ]);

    return jsonResponse({
      translated,
      cached: false,
      chars: cleaned.length,
    });
  },
};
