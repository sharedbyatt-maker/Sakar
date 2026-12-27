export function preservesValues(source: string, output: string) {
  const values = (s: string) => s.normalize("NFKC")
    .replace(/[၀-၉๐-๙]/g, c => String(c.charCodeAt(0) - (c >= '၀' ? 0x1040 : 0xe50)))
    .replace(/(\d),(?=\d{3}(?:\D|$))/g, "$1")
    .match(/[-−]?\d+(?:\.\d+)?/g)?.map(x => x.replace("−","-")).sort() ?? [];
  const expected = values(source);
  if (expected.length && expected.join("|") !== values(output).join("|")) return false;
  for (const currency of ["$", "€", "£", "฿", "¥"]) {
    if (source.includes(currency) && !output.includes(currency)) return false;
  }
  return output.trim().length > 0;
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
