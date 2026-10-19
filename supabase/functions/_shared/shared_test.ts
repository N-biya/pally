import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import { fail, HttpError } from "./errors.ts";
import { base64Bytes, checkAudio } from "./limits.ts";
import { sanitizeLog } from "./log.ts";

Deno.test("logger drops anything not allow-listed", () => {
  const out = sanitizeLog({
    requestId: "r",
    businessId: "b",
    text: "2 pound cake for 0300 1234567",
    transcript: "…",
    address: "House 12",
    status: "ok",
    latencyMs: 12,
    nested: { a: 1 },
  });
  assertEquals(out, {
    requestId: "r",
    businessId: "b",
    status: "ok",
    latencyMs: 12,
    refused: 4,
  });
});

Deno.test("fail gives stable codes and statuses", async () => {
  const r = fail("ai_busy", { retryAfter: 30 });
  assertEquals(r.status, 503);
  assertEquals(r.headers.get("retry-after"), "30");
  assertEquals(await r.json(), { code: "ai_busy", retryAfter: 30 });
  assertEquals(fail("quota_exceeded").status, 429);
});

Deno.test("base64 size without decoding", () => {
  assertEquals(base64Bytes(btoa("hello")), 5);
  assertEquals(base64Bytes(btoa("hell")), 4);
  assertEquals(base64Bytes(btoa("hel")), 3);
});

Deno.test("audio checks", () => {
  checkAudio("audio/ogg; codecs=opus", "AAAA");
  assertThrows(() => checkAudio("text/plain", "AAAA"), HttpError);
});
