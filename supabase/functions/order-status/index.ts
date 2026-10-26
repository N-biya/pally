// order-status edge function (public, no JWT; see supabase/config.toml, SEC §11.3).
import { log } from "../_shared/log.ts";
import { verifyTurnstile } from "../_shared/public.ts";
import { status } from "../_shared/public_handlers.ts";
import { supabasePublicStore } from "../_shared/public_store.ts";
import { serviceClient } from "../_shared/supabase.ts";

const store = supabasePublicStore(serviceClient());

Deno.serve((req) =>
  status(req, {
    store,
    now: () => new Date(),
    log,
    turnstile: (t) => verifyTurnstile(t),
  })
);
