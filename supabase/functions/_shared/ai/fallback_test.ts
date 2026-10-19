import { assertEquals, assertRejects, assertThrows } from "jsr:@std/assert@1";
import { HttpError } from "../errors.ts";
import { DEFAULT_GEMINI_MODELS, parserFromEnv } from "./factory.ts";
import { FallbackParser } from "./fallback.ts";
import type { OrderParser } from "./provider.ts";

/** A parser that replays [outcomes] (Error = throw) and counts calls. */
function scripted(model: string, outcomes: (unknown | Error)[]) {
  const p = {
    model,
    calls: 0,
    parseText() {
      p.calls++;
      const next = outcomes.shift();
      return next instanceof Error
        ? Promise.reject(next)
        : Promise.resolve(next);
    },
    parseAudio() {
      return p.parseText();
    },
  };
  return p;
}

const busy = (s: number) => new HttpError("ai_busy", { retryAfter: s });
const input = { system: "", user: "" };

Deno.test("moves on when busy and rests the spent one", async () => {
  let now = 0;
  const a = scripted("a", [busy(60), "a-ok"]);
  const b = scripted("b", ["b-1", "b-2"]);
  const chain = new FallbackParser([a, b], () => now);
  assertEquals(await chain.parseText(input), "b-1");
  assertEquals(chain.model, "b");
  assertEquals(await chain.parseText(input), "b-2"); // a still resting
  assertEquals(a.calls, 1);
  now = 61_000;
  assertEquals(await chain.parseText(input), "a-ok");
  assertEquals(chain.model, "a");
});

Deno.test("any provider failure moves on; overloaded rests", async () => {
  const now = 0;
  const flaky = scripted("flaky", [
    new HttpError("ai_failed", { restFor: 60 }),
  ]);
  const bad = scripted("bad", [new HttpError("ai_failed"), "bad-ok"]);
  const last = scripted("last", ["last-1"]);
  const chain = new FallbackParser([flaky, bad, last], () => now);
  assertEquals(await chain.parseText(input), "last-1");
  assertEquals(await chain.parseText(input), "bad-ok"); // flaky resting
  assertEquals(flaky.calls, 1);
});

Deno.test("no new provider after the time budget", async () => {
  let now = 0;
  const slow = {
    ...scripted("slow", []),
    parseText() {
      now += 21_000;
      return Promise.reject(new HttpError("ai_failed"));
    },
  };
  const never = scripted("never", ["x"]);
  const e = await assertRejects(
    () => new FallbackParser([slow, never], () => now).parseText(input),
    HttpError,
  );
  assertEquals(e.code, "ai_failed");
  assertEquals(never.calls, 0);
});

Deno.test("all busy: ai_busy with the shortest wait, capped", async () => {
  const chain = new FallbackParser([
    scripted("a", [busy(90_000)]),
    scripted("b", [busy(120)]),
  ], () => 0);
  const e = await assertRejects(() => chain.parseText(input), HttpError);
  assertEquals([e.code, e.extra], ["ai_busy", { retryAfter: 120 }]);
  const capped = await assertRejects(
    () => new FallbackParser([scripted("a", [busy(90_000)])]).parseText(input),
    HttpError,
  );
  assertEquals(capped.extra, { retryAfter: 3600 });
});

Deno.test("all failed (none busy) is ai_failed", async () => {
  const e = await assertRejects(
    () =>
      new FallbackParser([
        scripted("a", [new HttpError("ai_failed", { restFor: 3600 })]),
      ]).parseText(input),
    HttpError,
  );
  assertEquals(e.code, "ai_failed");
});

Deno.test("env builds Gemini models then Groq; no key fails closed", () => {
  const env = (vars: Record<string, string>) => ({
    get: (k: string) => vars[k],
  });
  const models = (p: OrderParser) =>
    (p as unknown as { parsers: OrderParser[] }).parsers.map((x) => x.model);
  assertEquals(
    models(parserFromEnv(env({ GEMINI_API_KEY: "k", AI_MODEL: "g1, g2" }))),
    ["g1", "g2"],
  );
  assertEquals(
    models(parserFromEnv(env({ GEMINI_API_KEY: "k", GROQ_API_KEY: "q" }))),
    [...DEFAULT_GEMINI_MODELS, "openai/gpt-oss-120b"],
  );
  assertEquals(
    models(parserFromEnv(env({ GROQ_API_KEY: "q", GROQ_MODEL: "m" }))),
    ["m"],
  );
  assertThrows(() => parserFromEnv(env({})));
});
