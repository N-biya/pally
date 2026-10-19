import { geminiResponseSchema } from "./gemini_schema.ts";
import { parseJsonText, providerFetch } from "./http.ts";
import type { OrderParser, ParseAudioInput, ParseInput } from "./provider.ts";

export const GEMINI_TIMEOUT_MS = 25_000;

type Fetch = typeof fetch;

/**
 * Gemini over REST with structured JSON output (ARCH §6.3); errors follow
 * [providerFetch].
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
      {
        inlineData: { mimeType: input.audioMimeType, data: input.audioBase64 },
      },
    ]);
  }

  private async generate(
    input: ParseInput,
    parts: unknown[],
  ): Promise<unknown> {
    const body = JSON.stringify({
      systemInstruction: { parts: [{ text: input.system }] },
      contents: [{ role: "user", parts }],
      generationConfig: {
        temperature: 0,
        responseMimeType: "application/json",
        responseSchema: geminiResponseSchema,
      },
    });
    const res = await providerFetch(
      this.fetchFn,
      `https://generativelanguage.googleapis.com/v1beta/models/${
        encodeURIComponent(this.model)
      }:generateContent`,
      () => ({
        method: "POST",
        headers: {
          "content-type": "application/json",
          "x-goog-api-key": this.apiKey,
        },
        body,
      }),
      this.timeoutMs,
    );
    return extractJson(await res.json());
  }
}

/** The first candidate's JSON text, parsed; anything else is ai_failed. */
export function extractJson(payload: unknown): unknown {
  const text = (payload as {
    candidates?: { content?: { parts?: { text?: string }[] } }[];
  })?.candidates?.[0]?.content?.parts?.map((p) => p.text ?? "").join("");
  return parseJsonText(text);
}
