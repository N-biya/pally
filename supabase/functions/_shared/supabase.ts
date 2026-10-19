import { createClient, SupabaseClient } from "npm:@supabase/supabase-js@2";
import type { AuthLookups } from "./auth.ts";
import { type CatalogStore, compactCatalog } from "./catalog.ts";
import type { QuotaStore } from "./quota.ts";
import type { ParseLogStore } from "./parse_log.ts";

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

/**
 * Real [CatalogStore] (service role, so filters are explicit): the
 * business type plus active, undeleted products and variants.
 */
export const supabaseCatalogStore = (db: SupabaseClient): CatalogStore => ({
  async load(businessId) {
    const [biz, products, variants] = await Promise.all([
      db.from("businesses").select("type").eq("id", businessId).single(),
      db.from("products")
        .select("id, name, name_ur, aliases, unit, sort_order")
        .eq("business_id", businessId)
        .eq("is_active", true)
        .is("deleted_at", null),
      db.from("product_variants")
        .select("id, product_id, name, price, sort_order")
        .eq("business_id", businessId)
        .eq("is_active", true)
        .is("deleted_at", null),
    ]);
    if (biz.error || products.error || variants.error) {
      throw new Error("catalog lookup failed");
    }
    const live = new Set(products.data.map((p) => p.id));
    return {
      businessType: biz.data.type,
      products: compactCatalog(
        products.data,
        variants.data.filter((v) => live.has(v.product_id)),
      ),
    };
  },
});

/** Real [ParseLogStore]: one metadata row per provider call. */
export const supabaseParseLog = (db: SupabaseClient): ParseLogStore => ({
  async record(e) {
    const { error } = await db.from("ai_parse_log").insert({
      business_id: e.businessId,
      input_type: e.inputType,
      model: e.model,
      latency_ms: e.latencyMs,
      status: e.status,
      error_code: e.errorCode ?? null,
    });
    if (error) throw new Error("ai_parse_log insert failed");
  },
});
