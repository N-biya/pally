import { createClient, SupabaseClient } from "npm:@supabase/supabase-js@2";
import type { AuthLookups } from "./auth.ts";
import type { QuotaStore } from "./quota.ts";

const url = () => Deno.env.get("SUPABASE_URL")!;

/** Service-role client for server-only tables (`ai_usage`, `ai_parse_log`). */
export const serviceClient = (): SupabaseClient =>
  createClient(url(), Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });

/** Real [AuthLookups]: the caller's own JWT, so RLS scopes the lookup. */
export const supabaseAuthLookups = (): AuthLookups => ({
  async userFor(jwt) {
    const anon = createClient(url(), Deno.env.get("SUPABASE_ANON_KEY")!, {
      auth: { persistSession: false },
    });
    const { data, error } = await anon.auth.getUser(jwt);
    return error ? null : data.user?.id ?? null;
  },
  async businessFor(jwt, userId) {
    const user = createClient(url(), Deno.env.get("SUPABASE_ANON_KEY")!, {
      auth: { persistSession: false },
      global: { headers: { Authorization: `Bearer ${jwt}` } },
    });
    const { data } = await user
      .from("business_members")
      .select("business_id")
      .eq("user_id", userId)
      .limit(1)
      .maybeSingle();
    return data?.business_id ?? null;
  },
});

/** Real [QuotaStore]: the atomic `use_ai_quota` RPC (service role). */
export const supabaseQuotaStore = (db: SupabaseClient): QuotaStore => ({
  async use(businessId, day) {
    const { data, error } = await db
      .rpc("use_ai_quota", { p_business: businessId, p_day: day })
      .single<{ used: number; quota: number }>();
    if (error || !data) throw new Error("quota lookup failed");
    return data;
  },
});
