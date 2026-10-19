import {
  assertEquals,
  assertRejects,
  assertStringIncludes,
  assertThrows,
} from "jsr:@std/assert@1";
import { HttpError } from "../errors.ts";
import { extractJson, GeminiParser } from "./gemini.ts";

const input = { system: "SYS", user: "USER" };
const ok = (obj: unknown) =>
  Response.json({
    candidates: [{ content: { parts: [{ text: JSON.stringify(obj) }] } }],
  });

/** A fetch that replays [responses] and records requests. */
function fakeFetch(responses: (Response | Error)[]) {
  const requests: { url: string; init: RequestInit }[] = [];
  const fn = ((url: string, init: RequestInit) => {
    requests.push({ url, init });
    const next = responses.shift()!;
    return next instanceof Error ? Promise.reject(next) : Promise.resolve(next);
  }) as typeof fetch;
  return { fn, requests };
}

Deno.test("text: structured-output request, key in header", async () => {
  const { fn, requests } = fakeFetch([ok({ isOrder: true })]);
  const p = new GeminiParser("KEY", "gemini-x", fn);
  assertEquals(await p.parseText(input), { isOrder: true });
  const { url, init } = requests[0];
  assertStringIncludes(url, "/models/gemini-x:generateContent");
  assertEquals(url.includes("KEY"), false); // never in the URL (logs)
  assertEquals(
    (init.headers as Record<string, string>)["x-goog-api-key"],
    "KEY",
  );
  const body = JSON.parse(init.body as string);
  assertEquals(body.systemInstruction.parts[0].text, "SYS");
  assertEquals(body.generationConfig.responseMimeType, "application/json");
  assertEquals(body.generationConfig.responseSchema.type, "OBJECT");
});

Deno.test("audio is sent inline", async () => {
  const { fn, requests } = fakeFetch([ok({ isOrder: true })]);
  await new GeminiParser("K", "m", fn).parseAudio({
    ...input,
    audioBase64: "AAAA",
    audioMimeType: "audio/ogg",
  });
  const parts = JSON.parse(requests[0].init.body as string).contents[0].parts;
  assertEquals(parts[1], {
    inlineData: { mimeType: "audio/ogg", data: "AAAA" },
  });
});

Deno.test("one retry on 5xx, then success", async () => {
  const { fn, requests } = fakeFetch([
    new Response("oops", { status: 503 }),
    ok({ isOrder: false }),
  ]);
  assertEquals(await new GeminiParser("K", "m", fn).parseText(input), {
    isOrder: false,
  });
  assertEquals(requests.length, 2);
});

Deno.test("two 5xx in a row is ai_failed", async () => {
  const { fn } = fakeFetch([
    new Response("", { status: 500 }),
    new Response("", { status: 502 }),
  ]);
  const e = await assertRejects(
    () => new GeminiParser("K", "m", fn).parseText(input),
    HttpError,
  );
  assertEquals(e.code, "ai_failed");
});

Deno.test("timeouts retry once", async () => {
  const { fn, requests } = fakeFetch([
    new DOMException("timed out", "TimeoutError"),
    ok({ isOrder: true }),
  ]);
  await new GeminiParser("K", "m", fn).parseText(input);
  assertEquals(requests.length, 2);
});

Deno.test("provider 429 is ai_busy with retryAfter, no retry", async () => {
  const { fn, requests } = fakeFetch([
    new Response("quota", { status: 429, headers: { "retry-after": "12" } }),
  ]);
  const e = await assertRejects(
    () => new GeminiParser("K", "m", fn).parseText(input),
    HttpError,
  );
  assertEquals(e.code, "ai_busy");
  assertEquals(e.extra, { retryAfter: 12 });
  assertEquals(requests.length, 1);
});

Deno.test("4xx and unreadable output are ai_failed", async () => {
  const { fn } = fakeFetch([new Response("bad", { status: 400 })]);
  await assertRejects(
    () => new GeminiParser("K", "m", fn).parseText(input),
    HttpError,
  );
  assertThrows(() => extractJson({ candidates: [] }), HttpError);
  assertThrows(
    () =>
      extractJson({ candidates: [{ content: { parts: [{ text: "{" }] } }] }),
    HttpError,
  );
});

Deno.test("daily quota: retryAfter from Google's retryDelay", async () => {
  const { fn } = fakeFetch([
    new Response('{"error":{"details":[{"retryDelay": "62470.2s"}]}}', {
      status: 429,
    }),
  ]);
  const e = await assertRejects(
    () => new GeminiParser("K", "m", fn).parseText(input),
    HttpError,
  );
  assertEquals(e.extra, { retryAfter: 62471 });
});

Deno.test("missing model is ai_failed marked unavailable", async () => {
  const { fn } = fakeFetch([new Response("gone", { status: 404 })]);
  const e = await assertRejects(
    () => new GeminiParser("K", "m", fn).parseText(input),
    HttpError,
  );
  assertEquals([e.code, e.extra], ["ai_failed", { unavailable: 1 }]);
});
