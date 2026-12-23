import { collapseRepetitions, normalizeMyanmar, warmBurmese } from "./burmese";

interface AiBinding {
  run(model: string, input: Record<string, unknown>): Promise<unknown>;
}

export interface Env {
  TRANSLATE_CACHE: KVNamespace;
  AI: AiBinding;
  AZURE_TRANSLATOR_KEY?: string;
  AZURE_TRANSLATOR_REGION?: string;
  APP_API_TOKEN: string;
  MONTHLY_CHAR_LIMIT: string;
  RATE_LIMIT_PER_MIN: string;
  DAILY_IP_CHAR_LIMIT: string;
  MAX_TEXT_LENGTH: string;
}

const SUPPORTED_LANGS = new Set(["my", "en", "th", "ja", "zh-Hans"]);
const CACHE_TTL_SECONDS = 60 * 60 * 24 * 90; // 90 days
const EDGE_CACHE_TTL_SECONDS = 60 * 60 * 24 * 7; // 7 days in Cloudflare Edge Cache
const MAX_BODY_BYTES = 4096;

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

function currentMonthKey(): string {
  const now = new Date();
  const y = now.getUTCFullYear();
  const m = String(now.getUTCMonth() + 1).padStart(2, "0");
  return `quota:chars:${y}-${m}`;
}

function currentDayStamp(): string {
  const now = new Date();
  const y = now.getUTCFullYear();
  const m = String(now.getUTCMonth() + 1).padStart(2, "0");
  const d = String(now.getUTCDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

const WORKERS_AI_MODEL = "@cf/meta/m2m100-1.2b";

type Provider = "azure" | "workers-ai";

function activeProvider(env: Env): Provider {
  return env.AZURE_TRANSLATOR_KEY ? "azure" : "workers-ai";
}

function toWorkersAiLang(code: string): string {
  return code === "zh-Hans" ? "zh" : code;
}

async function translateWithAzure(
  env: Env,
  text: string,
  from: string,
  to: string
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
  });
  if (!res.ok) throw new Error(`azure_${res.status}`);
  const data = (await res.json()) as Array<{
    translations?: Array<{ text?: string }>;
  }>;
  return data?.[0]?.translations?.[0]?.text?.trim() ?? "";
}

async function translateWithWorkersAi(
  env: Env,
  text: string,
  from: string,
  to: string
): Promise<string> {
  const result = (await env.AI.run(WORKERS_AI_MODEL, {
    text,
    source_lang: toWorkersAiLang(from),
    target_lang: toWorkersAiLang(to),
  })) as { translated_text?: string };
  return result?.translated_text?.trim() ?? "";
}

function mapLangCode(code: string): string {
  if (code === "zh" || code === "zh-CN") return "zh-Hans";
  if (code === "jp") return "ja";
  return code;
}

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    const url = new URL(request.url);

    if (request.method === "GET" && url.pathname === "/health") {
      return jsonResponse({
        ok: true,
        service: "sakar-api",
        provider: activeProvider(env),
      });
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

    // 3. Per-IP per-minute rate limit (soft protection using KV)
    const ip = request.headers.get("CF-Connecting-IP") ?? "unknown";
    const minuteBucket = Math.floor(Date.now() / 60000);
    const rateKey = `rl:${ip}:${minuteBucket}`;
    const rateLimit = Number(env.RATE_LIMIT_PER_MIN || "30");
    const currentCount = Number((await env.TRANSLATE_CACHE.get(rateKey)) || "0");
    if (currentCount >= rateLimit) {
      return jsonResponse({ error: "rate_limited" }, 429);
    }
    ctx.waitUntil(
      env.TRANSLATE_CACHE.put(rateKey, String(currentCount + 1), {
        expirationTtl: 120,
      })
    );

    // 4. Parse & validate payload
    let rawBody: string;
    try {
      rawBody = await request.text();
    } catch {
      return jsonResponse({ error: "invalid_body" }, 400);
    }
    if (rawBody.length > MAX_BODY_BYTES) {
      return jsonResponse({ error: "payload_too_large" }, 413);
    }

    let payload: TranslateRequest;
    try {
      payload = JSON.parse(rawBody) as TranslateRequest;
    } catch {
      return jsonResponse({ error: "invalid_json" }, 400);
    }

    const from = mapLangCode((payload.from ?? "").trim());
    const to = mapLangCode((payload.to ?? "").trim());
    if (!SUPPORTED_LANGS.has(from) || !SUPPORTED_LANGS.has(to)) {
      return jsonResponse({ error: "unsupported_language" }, 400);
    }

    const maxLen = Number(env.MAX_TEXT_LENGTH || "500");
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

    // 5. L1 Cloudflare Edge Cache lookup (0 KV reads, 0 Azure quota)
    const hash = await sha256Hex(`${from}|${to}|${cleaned.toLowerCase()}`);
    const provider = activeProvider(env);
    const cacheKey = `tr:v2:${provider}:${hash}`;
    const edgeCache = caches.default;
    const edgeCacheReq = new Request(`https://cache.sakar.internal/${cacheKey}`);

    const edgeHit = await edgeCache.match(edgeCacheReq);
    if (edgeHit) {
      const translated = await edgeHit.text();
      if (translated) {
        return jsonResponse({ translated, cached: true, chars: 0 });
      }
    }

    // 6. L2 Shared KV cache lookup (dramatically reduces Azure F0 quota usage)
    const cached = await env.TRANSLATE_CACHE.get(cacheKey);
    if (cached !== null) {
      ctx.waitUntil(
        edgeCache.put(
          edgeCacheReq,
          new Response(cached, {
            headers: { "Cache-Control": `public, max-age=${EDGE_CACHE_TTL_SECONDS}` },
          })
        )
      );
      return jsonResponse({ translated: cached, cached: true, chars: 0 });
    }

    // 7. Per-IP daily character budget (prevents a single IP from draining monthly quota)
    const dailyIpLimit = Number(env.DAILY_IP_CHAR_LIMIT || "15000");
    const dailyIpKey = `rl:chars:${ip}:${currentDayStamp()}`;
    const dailyIpChars = Number((await env.TRANSLATE_CACHE.get(dailyIpKey)) || "0");
    if (dailyIpChars + cleaned.length > dailyIpLimit) {
      return jsonResponse({ error: "daily_ip_quota_reached" }, 429);
    }

    // 8. Monthly free-tier circuit breaker (protects against unexpected billing)
    const monthKey = currentMonthKey();
    const monthlyLimit = Number(env.MONTHLY_CHAR_LIMIT || "1900000");
    const usedChars = Number((await env.TRANSLATE_CACHE.get(monthKey)) || "0");
    if (usedChars + cleaned.length > monthlyLimit) {
      return jsonResponse({ error: "monthly_quota_reached" }, 503);
    }

    // 9. Translate: Azure Translator F0 (if key configured) -> fallback Workers AI
    let translated = "";
    try {
      translated =
        provider === "azure"
          ? await translateWithAzure(env, cleaned, from, to)
          : await translateWithWorkersAi(env, cleaned, from, to);
    } catch (err) {
      if (provider === "azure") {
        try {
          translated = await translateWithWorkersAi(env, cleaned, from, to);
        } catch {
          return jsonResponse({ error: "upstream_failed" }, 502);
        }
      } else {
        return jsonResponse(
          { error: "upstream_failed", detail: String(err) },
          502
        );
      }
    }
    if (!translated) {
      return jsonResponse({ error: "empty_translation" }, 502);
    }

    if (to === "my") {
      translated = warmBurmese(normalizeMyanmar(translated));
    }

    // 10. Store in Edge Cache + KV cache & update quota counters
    ctx.waitUntil(
      Promise.all([
        edgeCache.put(
          edgeCacheReq,
          new Response(translated, {
            headers: { "Cache-Control": `public, max-age=${EDGE_CACHE_TTL_SECONDS}` },
          })
        ),
        env.TRANSLATE_CACHE.put(cacheKey, translated, {
          expirationTtl: CACHE_TTL_SECONDS,
        }),
        env.TRANSLATE_CACHE.put(dailyIpKey, String(dailyIpChars + cleaned.length), {
          expirationTtl: 60 * 60 * 26,
        }),
        env.TRANSLATE_CACHE.put(monthKey, String(usedChars + cleaned.length), {
          expirationTtl: 60 * 60 * 24 * 35,
        }),
      ])
    );

    return jsonResponse({
      translated,
      cached: false,
      chars: cleaned.length,
    });
  },
};
