// keep-alive edge function (no JWT; see supabase/config.toml).
import { createClient } from "npm:@supabase/supabase-js@2";
import { handle } from "./handler.ts";

const supabase = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false } },
);

Deno.serve((req) => handle(req, () => supabase.rpc("keep_alive")));
