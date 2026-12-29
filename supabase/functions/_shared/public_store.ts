import type { SupabaseClient } from "npm:@supabase/supabase-js@2";
import type { PageSettings } from "./capacity.ts";

const url = () => Deno.env.get("SUPABASE_URL") ?? "";

/** What the public functions may know about a business. */
export type PublicBusiness = {
  id: string;
  name: string;
  enabled: boolean;
  pausedUntil: Date | null;
  settings: PageSettings;
  deliveryChargePaisa: number;
  whatsappPhone: string | null;
};

export type PublicVariant = { id: string; name: string; pricePaisa: number };
export type PublicProduct = {
  id: string;
  name: string;
  nameUr: string | null;
  description: string | null;
  unit: string;
  unitLabel: string | null;
  pricePaisa: number;
  imageUrl: string | null;
  variants: PublicVariant[];
};

/** A request as the status page may show it (no phone, no address). */
export type StatusRow = {
  requestNumber: number;
  status: string;
  closedAt: Date | null;
  createdAt: Date;
  deliveryType: string;
  deliveryDate: string;
  priced: unknown;
  businessName: string;
  businessId: string;
  requestId: string;
  hasProof: boolean;
};

/** Server-side data access for the public functions (service role). */
export interface PublicStore {
  globalEnabled(): Promise<boolean>;
  businessBySlug(slug: string): Promise<PublicBusiness | null>;
  publicProducts(businessId: string): Promise<PublicProduct[]>;
  bookings(businessId: string, day: string): Promise<number>;
  hit(key: string, max: number, windowSecs: number): Promise<boolean>;
  createRequest(
    businessId: string,
    row: Record<string, unknown>,
    tokenHash: string,
  ): Promise<number>;
  requestByTokenHash(hash: string): Promise<StatusRow | null>;
  saveProof(
    row: StatusRow,
    bytes: Uint8Array,
    contentType: string,
    claimedPaisa: number | null,
  ): Promise<void>;
}

const paisa = (v: unknown) => Math.round(Number(v ?? 0) * 100);

export const supabasePublicStore = (db: SupabaseClient): PublicStore => ({
  async globalEnabled() {
    const { data } = await db.from("app_config").select("value")
      .eq("key", "public_page_global_enabled").maybeSingle();
    return data?.value !== false;
  },
  async businessBySlug(slug) {
    const { data, error } = await db.from("businesses")
      .select(
        "id, name, page_enabled, page_paused_until, page_settings, default_delivery_charge, whatsapp_phone",
      )
      .eq("public_slug", slug).is("deleted_at", null).maybeSingle();
    if (error) throw new Error("business lookup failed");
    if (!data) return null;
    return {
      id: data.id,
      name: data.name,
      enabled: data.page_enabled,
      pausedUntil: data.page_paused_until
        ? new Date(data.page_paused_until)
        : null,
      settings: (data.page_settings ?? {}) as PageSettings,
      deliveryChargePaisa: paisa(data.default_delivery_charge),
      whatsappPhone: data.whatsapp_phone,
    };
  },
  async publicProducts(businessId) {
    const { data, error } = await db.from("products")
      .select(
        "id, name, name_ur, description, unit, unit_label, base_price, sort_order, public_image_path, product_variants(id, name, price, is_active, sort_order, deleted_at)",
      )
      .eq("business_id", businessId).eq("is_public", true)
      .eq("is_active", true).is("deleted_at", null)
      .order("sort_order");
    if (error) throw new Error("products lookup failed");
    return (data ?? []).map((p) => ({
      id: p.id,
      name: p.name,
      nameUr: p.name_ur,
      description: p.description,
      unit: p.unit,
      unitLabel: p.unit_label,
      pricePaisa: paisa(p.base_price),
      imageUrl: p.public_image_path
        ? `${url()}/storage/v1/object/public/product-images/${p.public_image_path}`
        : null,
      variants: ((p.product_variants ?? []) as {
        id: string;
        name: string;
        price: unknown;
        is_active: boolean;
        sort_order: number;
        deleted_at: string | null;
      }[])
        .filter((v) => v.is_active && v.deleted_at === null)
        .sort((a, b) => a.sort_order - b.sort_order)
        .map((v) => ({ id: v.id, name: v.name, pricePaisa: paisa(v.price) })),
    }));
  },
  async bookings(businessId, day) {
    const { data, error } = await db.rpc("day_bookings", {
      bid: businessId,
      d: day,
    });
    if (error) throw new Error("bookings lookup failed");
    return data as number;
  },
  async hit(key, max, windowSecs) {
    const { data, error } = await db.rpc("rate_limit_hit", {
      k: key,
      max,
      window_secs: windowSecs,
    });
    if (error) throw new Error("rate limit failed");
    return data as boolean;
  },
  async createRequest(businessId, row, tokenHash) {
    const { data, error } = await db.rpc("create_order_request", {
      bid: businessId,
      r: row,
      token_hash: tokenHash,
    });
    if (error) throw new Error("request insert failed");
    return data as number;
  },
  async requestByTokenHash(hash) {
    const { data, error } = await db.from("order_requests")
      .select(
        "id, business_id, request_number, status, closed_at, created_at, delivery_type, delivery_date, priced, proof_path, businesses(name)",
      )
      .eq("status_token_hash", hash).maybeSingle();
    if (error) throw new Error("status lookup failed");
    if (!data) return null;
    return {
      requestId: data.id,
      businessId: data.business_id,
      requestNumber: data.request_number,
      status: data.status,
      closedAt: data.closed_at ? new Date(data.closed_at) : null,
      createdAt: new Date(data.created_at),
      deliveryType: data.delivery_type,
      deliveryDate: data.delivery_date,
      priced: data.priced,
      businessName: (data.businesses as unknown as { name: string })?.name ??
        "",
      hasProof: data.proof_path !== null,
    };
  },
  async saveProof(row, bytes, contentType, claimedPaisa) {
    const ext = contentType === "image/webp" ? "webp" : "jpg";
    const path =
      `${row.businessId}/${row.requestId}/${crypto.randomUUID()}.${ext}`;
    const up = await db.storage.from("request-proofs").upload(path, bytes, {
      contentType,
      upsert: false,
    });
    if (up.error) throw new Error("proof upload failed");
    // Single use: only a request without a proof takes one.
    const { data, error } = await db.from("order_requests")
      .update({
        proof_path: path,
        claimed_amount: claimedPaisa === null ? null : claimedPaisa / 100,
      })
      .eq("id", row.requestId).is("proof_path", null).select("id");
    if (error || !data?.length) {
      await db.storage.from("request-proofs").remove([path]);
      throw new Error("proof already attached");
    }
  },
});
