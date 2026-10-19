import {
  assertEquals,
  assertRejects,
  assertStringIncludes,
} from "jsr:@std/assert@1";
import { HttpError } from "../errors.ts";
import { GroqParser, toJsonSchema } from "./groq.ts";
import { AUDIO_INPUT_LINE } from "./prompt.ts";

const chatOk = (obj: unknown) =>
  Response.json({ choices: [{ message: { content: JSON.stringify(obj) } }] });

function fakeFetch(responses: Response[]) {
  const requests: { url: string; init: RequestInit }[] = [];
  const fn = ((url: string, init: RequestInit) => {
    requests.push({ url, init });
    return Promise.resolve(responses.shift()!);
  }) as typeof fetch;
  return { fn, requests };
}

const parser = (fn: typeof fetch) =>
  new GroqParser("KEY", "llm-x", "stt-x", fn);

Deno.test("text: chat completion with JSON schema, bearer key", async () => {
  const { fn, requests } = fakeFetch([chatOk({ isOrder: true })]);
  assertEquals(
    await parser(fn).parseText({ system: "SYS", user: "USER" }),
    { isOrder: true },
  );
  const [r] = requests;
  assertStringIncludes(r.url, "/chat/completions");
  assertEquals(
    (r.init.headers as Record<string, string>).authorization,
    "Bearer KEY",
  );
  const body = JSON.parse(r.init.body as string);
  assertEquals(body.model, "llm-x");
  assertEquals(body.messages[1].content, "USER");
  assertEquals(body.response_format.type, "json_schema");
});

Deno.test("audio: transcribe, parse the fenced transcript", async () => {
  const { fn, requests } = fakeFetch([
    Response.json({ text: " 2 pound cake kal " }),
    chatOk({ isOrder: true, transcript: "model's own" }),
  ]);
  const result = await parser(fn).parseAudio({
    system: "SYS",
    user: `TODAY: x\n${AUDIO_INPUT_LINE}`,
    audioBase64: "AAEC",
    audioMimeType: "audio/ogg",
  });
  assertEquals(result, { isOrder: true, transcript: "2 pound cake kal" });
  assertStringIncludes(requests[0].url, "/audio/transcriptions");
  const form = requests[0].init.body as FormData;
  assertEquals(form.get("model"), "stt-x");
  assertEquals((form.get("file") as File).name, "voice.ogg");
  const user = JSON.parse(requests[1].init.body as string).messages[1].content;
  assertStringIncludes(user, "<<<MESSAGE\n2 pound cake kal\nMESSAGE>>>");
});

Deno.test("429 is ai_busy; empty transcript is ai_failed", async () => {
  const busy = await assertRejects(
    () =>
      parser(fakeFetch([new Response("", { status: 429 })]).fn)
        .parseText({ system: "", user: "" }),
    HttpError,
  );
  assertEquals(busy.code, "ai_busy");
  const failed = await assertRejects(
    () =>
      parser(fakeFetch([Response.json({ text: "" })]).fn).parseAudio({
        system: "",
        user: AUDIO_INPUT_LINE,
        audioBase64: "AA==",
        audioMimeType: "audio/ogg",
      }),
    HttpError,
  );
  assertEquals(failed.code, "ai_failed");
});

Deno.test("schema conversion: nullable becomes a null type", () => {
  assertEquals(
    toJsonSchema({
      type: "OBJECT",
      properties: {
        a: { type: "STRING", nullable: true },
        c: { type: "STRING", enum: ["x"], nullable: true },
        l: { type: "ARRAY", items: { type: "INTEGER" } },
      },
      required: ["a"],
    }),
    {
      type: "object",
      properties: {
        a: { type: ["string", "null"] },
        c: { type: ["string", "null"], enum: ["x", null] },
        l: { type: "array", items: { type: "integer" } },
      },
      required: ["a"],
    },
  );
});
