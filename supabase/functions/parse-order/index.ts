// parse-order edge function (JWT required; see supabase/config.toml).
import { log } from "../_shared/log.ts";
import {
  serviceClient,
  supabaseAuthLookups,
  supabaseQuotaStore,
} from "../_shared/supabase.ts";
import { handle } from "./handler.ts";
import { makeParse } from "./pipeline.ts";

const auth = supabaseAuthLookups();
const parse = makeParse({ quota: supabaseQuotaStore(serviceClient()) });

Deno.serve((req) => handle(req, { auth, log, parse }));
