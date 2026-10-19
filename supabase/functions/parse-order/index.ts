// parse-order edge function (JWT required; see supabase/config.toml).
import { parserFromEnv } from "../_shared/ai/factory.ts";
import { type OrderParser, UnavailableParser } from "../_shared/ai/provider.ts";
import { log } from "../_shared/log.ts";
import {
  serviceClient,
  supabaseAuthLookups,
  supabaseCatalogStore,
  supabaseParseLog,
  supabaseQuotaStore,
} from "../_shared/supabase.ts";
import { handle } from "./handler.ts";
import { makeParse } from "./pipeline.ts";

const db = serviceClient();
const auth = supabaseAuthLookups();
const parse = makeParse({
  quota: supabaseQuotaStore(db),
  catalog: supabaseCatalogStore(db),
  parser: configuredParser(),
  parseLog: supabaseParseLog(db),
});

/** Fails closed (ai_failed) until an AI provider secret is set. */
function configuredParser(): OrderParser {
  try {
    return parserFromEnv(Deno.env);
  } catch {
    log("parse-order", { status: "provider_unconfigured" });
    return new UnavailableParser();
  }
}

Deno.serve((req) => handle(req, { auth, log, parse }));
