import { languageName } from "./prompts.ts";
import type { Prompt, Provider } from "./provider.ts";

const ARABIC = /\p{Script=Arabic}/gu;
const SCRIPTS: Record<string, RegExp> = {
  ar: ARABIC, fa: ARABIC, ur: ARABIC, he: /\p{Script=Hebrew}/gu, ru: /\p{Script=Cyrillic}/gu, uk: /\p{Script=Cyrillic}/gu,
  zh: /\p{Script=Han}/gu, ja: /[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}]/gu, ko: /\p{Script=Hangul}/gu,
  hi: /\p{Script=Devanagari}/gu, bn: /\p{Script=Bengali}/gu, el: /\p{Script=Greek}/gu, th: /\p{Script=Thai}/gu,
};
const ENGLISH = /\b(the|and|of|to|is|are|was|were|with|that|for|this|from|by)\b/giu;

/** Whether text is in the language that was asked for: by its letters, or by how English it reads. */
export function isInLanguage(sample: string, language: string): boolean {
  const base = language.split("-")[0]!.toLowerCase();
  if (base === "en") return true;
  const script = SCRIPTS[base];
  if (script) {
    const letters = sample.match(/\p{L}/gu)?.length ?? 0;
    return letters === 0 || (sample.match(script)?.length ?? 0) / letters > 0.4;
  }
  const words = sample.match(/\p{L}+/gu)?.length ?? 0;
  return words < 8 || (sample.match(ENGLISH)?.length ?? 0) / words < 0.12;
}

/** All the text in an answer, without its field names. */
export const texts = (value: unknown): string =>
  typeof value === "string" ? value
    : Array.isArray(value) ? value.map(texts).join(" ")
      : value && typeof value === "object" ? Object.values(value).map(texts).join(" ") : "";

/**
 * Asks for an answer in a language, and once more when the model answered in the language of the
 * sources, which the open models do now and then.
 * @param written picks what must be in that language; quotes, for one, stay as they are.
 */
export async function inLanguage(ai: Provider, language: string, prompt: Prompt, schema: object, tokens: number,
                                 written: (answer: any) => unknown = (x) => x?.sections ?? x,
                                 onText?: (soFar: string) => void): Promise<any> {
  const name = languageName(language);
  // Last in the prompt, where models heed it most.
  const ask = (p: Prompt) => (onText && ai.stream ? ai.stream(p, schema, tokens, onText) : ai.generate(p, schema, tokens));
  const first = await ask({ ...prompt, user: `${prompt.user}\n\nWrite in ${name}, whatever the language of the material.` });
  if (isInLanguage(texts(written(first)), language)) return first;
  return ask({ ...prompt, user: `${prompt.user}\n\nWrite every field in ${name}. Translate: the material is in another language, and an answer in that language is wrong.` });
}
