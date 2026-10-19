// parse-order edge function (JWT required; see supabase/config.toml).
import { HttpError } from "../_shared/errors.ts";
import { log } from "../_shared/log.ts";
import { supabaseAuthLookups } from "../_shared/supabase.ts";
import { handle } from "./handler.ts";

const auth = supabaseAuthLookups();

Deno.serve((req) =>
  handle(req, {
    auth,
    log,
    // AI-02…05 wire quota, catalog, the provider and validation here.
    parse: () => Promise.reject(new HttpError("ai_failed")),
  })
);
