/**
 * Burmese NLP normalization and spoken-style polish utilities
 * adapted from kowinhtike/myanmar-live-translator (MIT).
 */

const WRITTEN_ENDING_RE = /(ပါ|ဖြစ်|ရှိ|လို|သွား|လာ|စား|သောက်|ရွာ|ရ|လုပ်|ပေး|နေ|ပြော)သည်(\s*။|\s*$)/g;
const REPEAT_UNIT_RE = /([\s\S]{2,40}?)\1{2,}/g;

/**
 * Normalize common Myanmar Unicode combining mark order issues
 * and collapse redundant horizontal whitespace.
 */
export function normalizeMyanmar(text: string): string {
  return text
    .replace(/\u103a\u1037/g, "\u1037\u103a")
    .replace(/\u1036\u102f/g, "\u102f\u1036")
    .replace(/[ \t]+/g, " ")
    .trim();
}

/**
 * Soften formal written sentence endings ("သည်။" / "ပါသည်။" -> "ပါတယ်။")
 * so live subtitles read naturally in everyday conversation.
 */
export function warmBurmese(text: string): string {
  if (!text) return text;
  return text.replace(WRITTEN_ENDING_RE, (_, verb, end) =>
    (verb === "ပါ" ? "" : verb) + "ပါတယ်" + end);
}

/**
 * Collapse repeated ASR hallucination loops before calling paid/quota MT.
 */
export function collapseRepetitions(text: string, maxPasses = 3): string {
  let current = text.trim();
  for (let i = 0; i < maxPasses; i++) {
    const updated = current
      .replace(REPEAT_UNIT_RE, "$1")
      .replace(/[ \t]+/g, " ")
      .trim();
    if (updated === current) break;
    current = updated;
  }
  return current;
}
