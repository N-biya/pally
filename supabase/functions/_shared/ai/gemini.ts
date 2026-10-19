import { HttpError } from "../errors.ts";
import { geminiResponseSchema } from "./gemini_schema.ts";
import type {
  OrderParser,
  ParseAudioInput,
  ParseInput,
} from "./provider.ts";

export const GEMINI_TIMEOUT_MS = 25_000;
const DEFAULT_RETRY_AFTER_S = 30;

type Fetch = typeof fetch;

/**
 * Gemini over REST with structured JSON output (ARCH §6.3). 25 s timeout,
 * one retry on 5xx or timeout; provider 429 → `503 ai_busy` with
 * `retryAfter`. Nothing from Google's error bodies reaches the client.
 */
export class GeminiParser implements OrderParser {
  constructor(
    private readonly apiKey: string,
    readonly model: string,
    private readonly fetchFn: Fetch = fetch,
    private readonly timeoutMs = GEMINI_TIMEOUT_MS,
  ) {}

  parseText(input: ParseInput) {
    return this.generate(input, [{ text: input.user }]);
  }

  parseAudio(input: ParseAudioInput) {
    return this.generate(input, [
      { text: input.user },
      { inlineData: { mimeType: input.audioMimeType, data: input.audioBase64 } },
    ]);
  }

  private async generate(input: ParseInput, parts: unknown[]): Promise<unknown> {
    const body = JSON.stringify({
      systemInstruction: { parts: [{ text: input.system }] },
      contents: [{ role: "user", parts }],
      generationConfig: {
        temperature: 0,
        responseMimeType: "application/json",
        responseSchema: geminiResponseSchema,
      },
    });
    for (let attempt = 1; ; attempt++) {
      let res: Response;
      try {
        res = await this.fetchFn(
          `https://generativelanguage.googleapis.com/v1beta/models/${
            encodeURIComponent(this.model)
          }:generateContent`,
          {
            method: "POST",
            headers: {
              "content-type": "application/json",
              "x-goog-api-key": this.apiKey,
            },
            body,
            signal: AbortSignal.timeout(this.timeoutMs),
          },
        );
      } catch {
        // Timeout or network: one retry, then give up.
        if (attempt < 2) continue;
        throw new HttpError("ai_failed");
      }
      if (res.status === 429) {
        await res.body?.cancel();
        const after = Number(res.headers.get("retry-after"));
        throw new HttpError("ai_busy", {
          retryAfter: after > 0 ? Math.ceil(after) : DEFAULT_RETRY_AFTER_S,
        });
      }
      if (res.status >= 500 && attempt < 2) {
        await res.body?.cancel();
        continue;
      }
      if (!res.ok) {
        await res.body?.cancel();
        throw new HttpError("ai_failed");
      }
      return extractJson(await res.json());
    }
  }
}

/** The first candidate's JSON text, parsed; anything else is ai_failed. */
export function extractJson(payload: unknown): unknown {
  const text = (payload as {
    candidates?: { content?: { parts?: { text?: string }[] } }[];
  })?.candidates?.[0]?.content?.parts?.map((p) => p.text ?? "").join("");
  if (!text) throw new HttpError("ai_failed");
  try {
    return JSON.parse(text);
  } catch {
    throw new HttpError("ai_failed");
  }
}

/**
 * `AI_PROVIDER` (default gemini), `AI_MODEL`, `GEMINI_API_KEY` from the
 * function's secrets. A missing key fails closed.
 */
export function parserFromEnv(
  env: { get(key: string): string | undefined },
  fetchFn: Fetch = fetch,
): OrderParser {
  const provider = env.get("AI_PROVIDER") ?? "gemini";
  if (provider !== "gemini") throw new Error(`Unknown AI_PROVIDER`);
  const key = env.get("GEMINI_API_KEY");
  if (!key) throw new Error("GEMINI_API_KEY is not set");
  return new GeminiParser(
    key,
    env.get("AI_MODEL") ?? "gemini-flash-latest",
    fetchFn,
  );
}
