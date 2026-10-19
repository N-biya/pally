import { FallbackParser } from "./fallback.ts";
import { GeminiParser } from "./gemini.ts";
import { GroqParser } from "./groq.ts";
import type { OrderParser } from "./provider.ts";

/**
 * Free-tier Gemini models, best first. Each has its own daily quota, so
 * the chain stretches the free allowance (ARCH §6.3).
 */
export const DEFAULT_GEMINI_MODELS = [
  "gemini-flash-latest",
  "gemini-3.7-flash",
  "gemini-3.5-flash",
  "gemini-flash-lite-latest",
  "gemini-2.5-flash",
];
export const DEFAULT_GROQ_MODEL = "openai/gpt-oss-120b";
export const DEFAULT_GROQ_TRANSCRIBE_MODEL = "whisper-large-v3";

type Fetch = typeof fetch;

/**
 * The parser chain from the function's secrets: Gemini models
 * (`GEMINI_API_KEY`, `AI_MODEL` = comma list) then Groq (`GROQ_API_KEY`,
 * `GROQ_MODEL`, `GROQ_TRANSCRIBE_MODEL`). No key at all fails closed.
 */
export function parserFromEnv(
  env: { get(key: string): string | undefined },
  fetchFn: Fetch = fetch,
): OrderParser {
  const parsers: OrderParser[] = [];
  const gemini = env.get("GEMINI_API_KEY");
  if (gemini) {
    const models = env.get("AI_MODEL")?.split(",").map((m) => m.trim())
      .filter(Boolean);
    for (const m of models?.length ? models : DEFAULT_GEMINI_MODELS) {
      parsers.push(new GeminiParser(gemini, m, fetchFn));
    }
  }
  const groq = env.get("GROQ_API_KEY");
  if (groq) {
    parsers.push(
      new GroqParser(
        groq,
        env.get("GROQ_MODEL") ?? DEFAULT_GROQ_MODEL,
        env.get("GROQ_TRANSCRIBE_MODEL") ?? DEFAULT_GROQ_TRANSCRIBE_MODEL,
        fetchFn,
      ),
    );
  }
  if (parsers.length === 0) throw new Error("no AI provider key is set");
  return new FallbackParser(parsers);
}
