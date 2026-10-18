import { assertEquals } from "jsr:@std/assert@1";
import { handle } from "./handler.ts";

const get = new Request("http://localhost/keep-alive");

Deno.test("GET returns ok after a successful ping", async () => {
  const res = await handle(get, () => Promise.resolve({ error: null }));
  assertEquals(res.status, 200);
  assertEquals(await res.json(), { ok: true });
});

Deno.test("database errors are 503 without details", async () => {
  const res = await handle(
    get,
    () => Promise.resolve({ error: { message: "secret detail" } }),
  );
  assertEquals(res.status, 503);
  assertEquals(await res.json(), { ok: false });
});

Deno.test("non-GET is rejected without pinging", async () => {
  let pinged = false;
  const res = await handle(
    new Request("http://localhost/keep-alive", { method: "POST" }),
    () => {
      pinged = true;
      return Promise.resolve({ error: null });
    },
  );
  assertEquals(res.status, 405);
  assertEquals(pinged, false);
});
