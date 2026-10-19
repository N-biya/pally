import { assertEquals } from "jsr:@std/assert@1";
import type { AuthLookups } from "../_shared/auth.ts";
import { MAX_BODY_BYTES } from "../_shared/limits.ts";
import { handle, type ParseOrderDeps } from "./handler.ts";

const draftId = "0192a0b0-0000-7000-8000-000000000001";
const okAuth: AuthLookups = {
  userFor: (jwt) => Promise.resolve(jwt === "good" ? "user-1" : null),
  businessFor: (_jwt, uid) =>
    Promise.resolve(uid === "user-1" ? "biz-1" : null),
};

function deps(over: Partial<ParseOrderDeps> = {}) {
  const logs: Record<string, unknown>[] = [];
  const calls: unknown[] = [];
  const d: ParseOrderDeps = {
    auth: okAuth,
    log: (_e, f) => logs.push(f),
    parse: (caller, input) => {
      calls.push({ caller, input });
      return Promise.resolve({ isOrder: true });
    },
    requestId: () => "req-1",
    ...over,
  };
  return { d, logs, calls };
}

const post = (body: unknown, jwt: string | null = "good") =>
  new Request("http://localhost/parse-order", {
    method: "POST",
    headers: jwt ? { authorization: `Bearer ${jwt}` } : {},
    body: typeof body === "string" ? body : JSON.stringify(body),
  });

const textBody = { draftId, inputType: "text", text: "2 pound cake kal" };

Deno.test("valid text reaches the parser with the caller's business", async () => {
  const { d, calls } = deps();
  const res = await handle(post(textBody), d);
  assertEquals(res.status, 200);
  assertEquals(await res.json(), { isOrder: true });
  assertEquals(
    (calls[0] as { caller: { businessId: string } }).caller.businessId,
    "biz-1",
  );
});

Deno.test("missing or bad JWT is unauthorized", async () => {
  for (const jwt of [null, "bad"]) {
    const res = await handle(post(textBody, jwt), deps().d);
    assertEquals(res.status, 401);
    assertEquals((await res.json()).code, "unauthorized");
  }
});

Deno.test("a user without a business is no_business", async () => {
  const { d } = deps({
    auth: { ...okAuth, businessFor: () => Promise.resolve(null) },
  });
  const res = await handle(post(textBody), d);
  assertEquals(res.status, 403);
  assertEquals((await res.json()).code, "no_business");
});

Deno.test("bad payloads are invalid_input and never parsed", async () => {
  const bad = [
    "not json",
    {},
    { ...textBody, inputType: "video" },
    { ...textBody, text: "" },
    { ...textBody, text: "x".repeat(4001) },
    { ...textBody, draftId: "nope" },
    // business_id from the client is never accepted
    { ...textBody, businessId: "someone-else" },
  ];
  for (const b of bad) {
    const { d, calls } = deps();
    const res = await handle(post(b), d);
    assertEquals(res.status, 400, JSON.stringify(b).slice(0, 40));
    assertEquals((await res.json()).code, "invalid_input");
    assertEquals(calls.length, 0);
  }
});

Deno.test("GET is invalid_input", async () => {
  const res = await handle(
    new Request("http://localhost/parse-order", {
      headers: { authorization: "Bearer good" },
    }),
    deps().d,
  );
  assertEquals(res.status, 400);
});

Deno.test("oversized bodies are 413", async () => {
  const res = await handle(
    post({ ...textBody, text: "x".repeat(MAX_BODY_BYTES + 1) }),
    deps().d,
  );
  assertEquals(res.status, 413);
  assertEquals((await res.json()).code, "payload_too_large");
});

Deno.test("audio: MIME allow-list and duration estimate", async () => {
  const audio = (mime: string, bytes: number) => ({
    draftId,
    inputType: "audio",
    audioMimeType: mime,
    audioBase64: "A".repeat(Math.ceil((bytes * 4) / 3 / 4) * 4),
  });
  const status = async (b: unknown) => (await handle(post(b), deps().d)).status;
  assertEquals(await status(audio("audio/ogg", 300_000)), 200);
  assertEquals(await status(audio("video/mp4", 1000)), 415);
  // 1 MB of Opus is about 4 min at 32 kbps: too long.
  assertEquals(await status(audio("audio/ogg", 1_000_000)), 413);
});

Deno.test("logs carry metadata only", async () => {
  const { d, logs } = deps({
    parse: () => Promise.reject(new Error("boom: secret text")),
  });
  const res = await handle(post(textBody), d);
  assertEquals(res.status, 500);
  assertEquals(await res.json(), { code: "internal" });
  const entry = JSON.stringify(logs);
  assertEquals(entry.includes("cake"), false);
  assertEquals(entry.includes("secret"), false);
  assertEquals((logs[0] as { errorCode: string }).errorCode, "internal");
});
