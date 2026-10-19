import { assertEquals } from "jsr:@std/assert@1";
import type { QuotaStore } from "../_shared/quota.ts";
import { handle } from "./handler.ts";
import { makeParse } from "./pipeline.ts";

const request = () =>
  new Request("http://localhost/parse-order", {
    method: "POST",
    headers: { authorization: "Bearer good" },
    body: JSON.stringify({
      draftId: "0192a0b0-0000-7000-8000-000000000001",
      inputType: "text",
      text: "1 cake",
    }),
  });

Deno.test("over quota is 429 quota_exceeded", async () => {
  const days: string[] = [];
  const quota: QuotaStore = {
    use: (_b, day) => {
      days.push(day);
      return Promise.resolve({ used: 61, quota: 60 });
    },
  };
  const res = await handle(request(), {
    auth: {
      userFor: () => Promise.resolve("u"),
      businessFor: () => Promise.resolve("biz"),
    },
    log: () => {},
    parse: makeParse({
      quota,
      now: () => new Date("2026-10-19T20:00:00Z"),
    }),
  });
  assertEquals(res.status, 429);
  assertEquals(await res.json(), { code: "quota_exceeded" });
  assertEquals(days, ["2026-10-20"]); // Karachi day
});
