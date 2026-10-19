import { decodeBase64 } from "jsr:@std/encoding@1/base64";
import { HttpError } from "../errors.ts";
import { geminiResponseSchema } from "./gemini_schema.ts";
import { parseJsonText, providerFetch } from "./http.ts";
import { withTranscript } from "./prompt.ts";
import type { OrderParser, ParseAudioInput, ParseInput } from "./provider.ts";

export const GROQ_TIMEOUT_MS = 15_000;
const BASE = "https://api.groq.com/openai/v1";

type Fetch = typeof fetch;
type Schema = Record<string, unknown>;

/** Gemini's OpenAPI-subset schema as plain JSON Schema (nullable → null). */
export function toJsonSchema(s: Schema): Schema {
  const out: Schema = {};
  const type = String(s.type).toLowerCase();
  out.type = s.nullable ? [type, "null"] : type;
  if (Array.isArray(s.enum)) {
    out.enum = s.nullable ? [...s.enum, null] : s.enum;
  }
  if (s.properties) {
    out.properties = Object.fromEntries(
      Object.entries(s.properties as Record<string, Schema>).map((
        [k, v],
      ) => [k, toJsonSchema(v)]),
    );
  }
  if (s.items) out.items = toJsonSchema(s.items as Schema);
  if (s.required) out.required = s.required;
  return out;
}

const responseSchema = toJsonSchema(geminiResponseSchema);

/**
 * Groq's OpenAI-compatible API (ARCH §6.3): the free fallback once the
 * Gemini quota is spent. Voice notes go through Groq speech-to-text first;
 * the transcript is then parsed like text and returned as `transcript`.
 */
export class GroqParser implements OrderParser {
  constructor(
    private readonly apiKey: string,
    readonly model: string,
    private readonly transcribeModel: string,
    private readonly fetchFn: Fetch = fetch,
    private readonly timeoutMs = GROQ_TIMEOUT_MS,
  ) {}

  parseText(input: ParseInput) {
    return this.chat(input.system, input.user);
  }

  async parseAudio(input: ParseAudioInput) {
    const transcript = await this.transcribe(input);
    const result = await this.chat(
      input.system,
      withTranscript(input.user, transcript),
    );
    if (result && typeof result === "object") {
      (result as { transcript?: string }).transcript = transcript;
    }
    return result;
  }

  private auth() {
    return { authorization: `Bearer ${this.apiKey}` };
  }

  private async chat(system: string, user: string): Promise<unknown> {
    const body = JSON.stringify({
      model: this.model,
      temperature: 0,
      messages: [
        { role: "system", content: system },
        { role: "user", content: user },
      ],
      response_format: {
        type: "json_schema",
        json_schema: { name: "order", schema: responseSchema },
      },
    });
    const res = await providerFetch(
      this.fetchFn,
      `${BASE}/chat/completions`,
      () => ({
        method: "POST",
        headers: { "content-type": "application/json", ...this.auth() },
        body,
      }),
      this.timeoutMs,
    );
    const payload = await res.json() as {
      choices?: { message?: { content?: string } }[];
    };
    return parseJsonText(payload?.choices?.[0]?.message?.content);
  }

  private async transcribe(input: ParseAudioInput): Promise<string> {
    const audio = new Blob([decodeBase64(input.audioBase64)], {
      type: input.audioMimeType,
    });
    const ext = input.audioMimeType.split("/")[1]?.split(";")[0] || "ogg";
    const res = await providerFetch(
      this.fetchFn,
      `${BASE}/audio/transcriptions`,
      () => {
        const form = new FormData();
        form.append("file", audio, `voice.${ext}`);
        form.append("model", this.transcribeModel);
        form.append("response_format", "json");
        form.append("temperature", "0");
        return { method: "POST", headers: this.auth(), body: form };
      },
      this.timeoutMs,
    );
    const text = ((await res.json()) as { text?: string })?.text?.trim();
    if (!text) throw new HttpError("ai_failed");
    return text;
  }
}
