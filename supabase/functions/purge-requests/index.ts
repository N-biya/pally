// purge-requests edge function (WEB-08, SEC §11.6): daily retention for
// order requests and their proof files. Called by a GitHub cron with the
// CRON_SECRET header; no user session.
import { log } from "../_shared/log.ts";
import { serviceClient } from "../_shared/supabase.ts";

const db = serviceClient();

Deno.serve(async (req) => {
  const secret = Deno.env.get("CRON_SECRET");
  if (!secret || req.headers.get("x-cron-secret") !== secret) {
    return new Response(null, { status: 404 });
  }
  const { data, error } = await db.rpc("purge_order_requests");
  if (error) {
    log("purge-requests", { status: "error", errorCode: "internal" });
    return new Response(null, { status: 500 });
  }
  const paths = ((data ?? []) as (string | null)[]).filter(
    (p): p is string => typeof p === "string",
  );
  for (let i = 0; i < paths.length; i += 100) {
    await db.storage.from("request-proofs").remove(paths.slice(i, i + 100));
  }
  log("purge-requests", { status: "ok", attempt: paths.length });
  return new Response(null, { status: 204 });
});
