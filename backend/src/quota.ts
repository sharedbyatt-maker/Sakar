import type { Env } from "./index";

export type Usage = "translate" | "ocr" | "understand";

export function reserve(current: number, cost: number, limit: number) {
  if (![current, cost, limit].every(Number.isSafeInteger) || cost < 1 ||
      current < 0 || limit < 1 || cost > limit - current) return null;
  return current + cost;
}

// One SQLite-backed object per UTC month. Store counts only, never user content.
export class MonthlyQuota {
  private state: DurableObjectState;
  private env: Env;
  constructor(state: DurableObjectState, env: Env) {
    this.state = state;
    this.env = env;
  }

  async fetch(request: Request): Promise<Response> {
    const { kind, cost } = await request.json<{kind: Usage; cost: number}>();
    const limits = {
      translate: this.env.MONTHLY_CHAR_LIMIT,
      ocr: this.env.MONTHLY_OCR_LIMIT,
      understand: this.env.MONTHLY_UNDERSTAND_LIMIT,
    };
    const ok = await this.state.storage.transaction(async tx => {
      const used = (await tx.get<number>(kind)) ?? 0;
      const next = reserve(used, cost, Number(limits[kind]));
      if (next === null) return false;
      await tx.put(kind, next);
      return true;
    });
    return new Response(null, {status: ok ? 204 : 429});
  }
}

export async function checkBudget(env: Env, kind: Usage, cost = 1): Promise<Response | null> {
  try {
    const ns = env.MONTHLY_QUOTA;
    const id = ns.idFromName(new Date().toISOString().slice(0, 7));
    const res = await ns.get(id).fetch("https://quota.internal/reserve", {
      method: "POST", body: JSON.stringify({kind, cost}),
    });
    if (res.status === 204) return null;
    if (res.status === 429) return Response.json({error: "monthly_quota_reached"}, {status: 429});
  } catch {
    // Fail closed if the budget cannot be verified.
  }
  return Response.json({error: "quota_unavailable"}, {status: 503});
}
