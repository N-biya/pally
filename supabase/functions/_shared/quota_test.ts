import { assertEquals, assertRejects } from "jsr:@std/assert@1";
import { HttpError } from "./errors.ts";
import { enforceQuota, karachiDate, type QuotaStore } from "./quota.ts";

/** In-memory twin of `use_ai_quota`. */
function memoryStore(quota: number) {
  const counts = new Map<string, number>();
  const store: QuotaStore = {
    use(businessId, day) {
      const key = `${businessId}/${day}`;
      const used = (counts.get(key) ?? 0) + 1;
      counts.set(key, used);
      return Promise.resolve({ used, quota });
    },
  };
  return { store, counts };
}

Deno.test("Karachi day rolls over at 19:00 UTC", () => {
  assertEquals(karachiDate(new Date("2026-10-19T18:59:59Z")), "2026-10-19");
  assertEquals(karachiDate(new Date("2026-10-19T19:00:00Z")), "2026-10-20");
  assertEquals(karachiDate(new Date("2026-10-19T00:30:00Z")), "2026-10-19");
});

Deno.test("allows up to the quota, then quota_exceeded", async () => {
  const { store } = memoryStore(2);
  const now = new Date("2026-10-19T10:00:00Z");
  assertEquals((await enforceQuota(store, "b", now)).used, 1);
  assertEquals((await enforceQuota(store, "b", now)).used, 2);
  const e = await assertRejects(() => enforceQuota(store, "b", now), HttpError);
  assertEquals(e.code, "quota_exceeded");
  // Another business and the next Karachi day are unaffected.
  assertEquals((await enforceQuota(store, "other", now)).used, 1);
  const tomorrow = new Date("2026-10-19T19:30:00Z");
  assertEquals((await enforceQuota(store, "b", tomorrow)).used, 1);
});
