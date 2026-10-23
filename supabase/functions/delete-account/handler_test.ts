import { assertEquals } from "jsr:@std/assert@1";
import { type DeleteAccountDeps, handle } from "./handler.ts";

const now = new Date("2026-10-24T10:00:00Z");
const minutesAgo = (m: number) => new Date(now.getTime() - m * 60_000);

/** In-memory backend: users, owned businesses and their proof files. */
function backend(signedIn = minutesAgo(1)) {
  const users = new Set(["user-1"]);
  const owned = new Map([["user-1", ["biz-1", "biz-2"]]]);
  const businesses = new Set(["biz-1", "biz-2"]);
  const files = new Map([["biz-1", ["a.jpg", "b.jpg"]], ["biz-2", []]]);
  const calls: string[] = [];
  const logs: Record<string, unknown>[] = [];
  const deps: DeleteAccountDeps = {
    now: () => now,
    log: (_e, f) => logs.push(f),
    accountFor: (jwt) =>
      Promise.resolve(
        jwt === "good" && users.has("user-1")
          ? { userId: "user-1", lastSignInAt: signedIn }
          : null,
      ),
    ownedBusinesses: (uid) =>
      Promise.resolve(
        (owned.get(uid) ?? []).filter((b) => businesses.has(b)),
      ),
    purgeStorage: (b) => {
      calls.push(`purge:${b}`);
      files.set(b, []);
      return Promise.resolve();
    },
    deleteBusiness: (b) => {
      calls.push(`business:${b}`);
      businesses.delete(b);
      return Promise.resolve();
    },
    deleteUser: (u) => {
      calls.push(`user:${u}`);
      users.delete(u);
      return Promise.resolve();
    },
  };
  return { deps, calls, logs, users, businesses, files };
}

const post = (jwt: string | null = "good", method = "POST") =>
  new Request("http://localhost/delete-account", {
    method,
    headers: jwt ? { authorization: `Bearer ${jwt}` } : {},
  });

Deno.test("deletes storage, then each owned business, then the user", async () => {
  const b = backend();
  const res = await handle(post(), b.deps);
  assertEquals(res.status, 200);
  assertEquals(await res.json(), { deleted: true });
  assertEquals(b.calls, [
    "purge:biz-1",
    "business:biz-1",
    "purge:biz-2",
    "business:biz-2",
    "user:user-1",
  ]);
  assertEquals(b.files.get("biz-1"), []);
  assertEquals(b.businesses.size, 0);
  assertEquals(b.users.size, 0);
});

Deno.test("no or bad JWT is unauthorized and touches nothing", async () => {
  for (const jwt of [null, "bad"]) {
    const b = backend();
    const res = await handle(post(jwt), b.deps);
    assertEquals(res.status, 401);
    assertEquals((await res.json()).code, "unauthorized");
    assertEquals(b.calls, []);
  }
});

Deno.test("needs a sign-in within the last 10 minutes", async () => {
  const b = backend(minutesAgo(11));
  const res = await handle(post(), b.deps);
  assertEquals(res.status, 403);
  assertEquals((await res.json()).code, "reauth_required");
  assertEquals(b.calls, []);

  const never = backend();
  never.deps.accountFor = () =>
    Promise.resolve({ userId: "user-1", lastSignInAt: null });
  assertEquals((await handle(post(), never.deps)).status, 403);
});

Deno.test("only POST", async () => {
  const b = backend();
  assertEquals((await handle(post("good", "GET"), b.deps)).status, 400);
  assertEquals(b.calls, []);
});

Deno.test("idempotent: a retry after a failed user delete finishes the job", async () => {
  const b = backend();
  const realDeleteUser = b.deps.deleteUser;
  b.deps.deleteUser = () => Promise.reject(new Error("admin api down"));
  const first = await handle(post(), b.deps);
  assertEquals(first.status, 500);
  assertEquals((await first.json()).code, "internal");
  assertEquals(b.businesses.size, 0); // business data already gone

  b.deps.deleteUser = realDeleteUser;
  b.calls.length = 0;
  const retry = await handle(post(), b.deps);
  assertEquals(retry.status, 200);
  assertEquals(b.calls, ["user:user-1"]);
  // After success the JWT no longer resolves.
  assertEquals((await handle(post(), b.deps)).status, 401);
});

Deno.test("logs carry no user id or content", async () => {
  const b = backend();
  await handle(post(), b.deps);
  for (const entry of b.logs) {
    assertEquals(JSON.stringify(entry).includes("user-1"), false);
  }
});
