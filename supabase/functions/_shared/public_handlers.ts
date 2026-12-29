/**
 * The public order-page functions (WEB-02/04/05/07), as pure handlers over
 * injected deps so every rejection is unit-tested (SEC §11.9).
 */
import { z } from "npm:zod@3.23.8";
import { dateProblem, openDays } from "./capacity.ts";
import type { Logger } from "./log.ts";
import {
  corsHeaders,
  ipKey,
  newStatusToken,
  normalizePkPhone,
  publicFail,
  PublicHttpError,
  publicJson,
  readCapped,
  sha256Hex,
} from "./public.ts";
import type { PublicStore, StatusRow } from "./public_store.ts";

export type PublicDeps = {
  store: PublicStore;
  now: () => Date;
  log: Logger;
  turnstile: (token: string | undefined) => Promise<boolean>;
  origins?: string[];
};

const SLUG = /^[a-z0-9](?:[a-z0-9-]{1,30}[a-z0-9])$/;
const MAX_ORDER_BYTES = 16 * 1024;
const MAX_PROOF_BYTES = 2 * 1024 * 1024;
const STATUS_TTL_MS = 30 * 24 * 3600_000;

/** Runs [body] with CORS, OPTIONS and error mapping shared by all four. */
async function wrap(
  req: Request,
  d: PublicDeps,
  method: "GET" | "POST",
  body: (cors: Record<string, string>) => Promise<Response>,
): Promise<Response> {
  const cors = corsHeaders(req, d.origins);
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: cors });
  }
  if (req.method !== method) return publicFail("not_found", cors);
  const started = d.now().getTime();
  try {
    const res = await body(cors);
    d.log("public", {
      status: res.status,
      latencyMs: d.now().getTime() - started,
    });
    return res;
  } catch (e) {
    const code = e instanceof PublicHttpError ? e.code : "internal";
    d.log("public", { status: "error", errorCode: code });
    return publicFail(code, cors);
  }
}

async function limit(d: PublicDeps, key: string, max: number, secs: number) {
  if (!(await d.store.hit(key, max, secs))) {
    throw new PublicHttpError("rate_limited");
  }
}

/** A business that takes page traffic; unknown and disabled look the same. */
async function liveBusiness(d: PublicDeps, slug: string | null) {
  if (!slug || !SLUG.test(slug)) throw new PublicHttpError("not_found");
  if (!(await d.store.globalEnabled())) {
    throw new PublicHttpError("unavailable");
  }
  const b = await d.store.businessBySlug(slug);
  if (!b || !b.enabled) throw new PublicHttpError("not_found");
  return b;
}

// public-menu (WEB-02) -------------------------------------------------------
export const menu = (req: Request, d: PublicDeps) =>
  wrap(req, d, "GET", async (cors) => {
    const now = d.now();
    await limit(d, await ipKey(req, now), 120, 60);
    const b = await liveBusiness(d, new URL(req.url).searchParams.get("slug"));
    const products = await d.store.publicProducts(b.id);
    const needsCounts = Number(b.settings.maxPerDay ?? 0) > 0;
    const counts = new Map<string, number>();
    if (needsCounts) {
      for (const day of openDays(now, b.settings, () => 0)) {
        counts.set(day.date, await d.store.bookings(b.id, day.date));
      }
    }
    const paused = b.pausedUntil !== null && b.pausedUntil > now;
    d.log("public-menu", { businessId: b.id });
    return publicJson(
      {
        business: {
          name: b.name,
          intro: typeof b.settings.intro === "string"
            ? b.settings.intro.slice(0, 140)
            : "",
          whatsappPhone: b.whatsappPhone,
          deliveryChargePaisa: b.deliveryChargePaisa,
        },
        paused,
        pausedUntil: paused ? b.pausedUntil!.toISOString() : null,
        products,
        days: openDays(now, b.settings, (day) => counts.get(day) ?? 0),
      },
      200,
      { ...cors, "cache-control": "public, max-age=60" },
    );
  });

// public-order (WEB-04) ------------------------------------------------------
const hhmm = z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/);
export const OrderInput = z.object({
  slug: z.string().max(32),
  items: z.array(
    z.object({
      productId: z.string().uuid(),
      variantId: z.string().uuid().optional(),
      qty: z.number().int().min(1).max(999),
      note: z.string().max(120).optional(),
    }).strict(),
  ).min(1).max(30),
  deliveryType: z.enum(["delivery", "pickup"]),
  deliveryDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
  windowStart: hhmm.optional(),
  windowEnd: hhmm.optional(),
  customerName: z.string().trim().min(1).max(60),
  customerPhone: z.string().max(20),
  addressText: z.string().trim().max(300).optional(),
  customerNote: z.string().trim().max(500).optional(),
  consent: z.literal(true),
  turnstileToken: z.string().max(2048).optional(),
}).strict();

export const order = (req: Request, d: PublicDeps) =>
  wrap(req, d, "POST", async (cors) => {
    const now = d.now();
    const text = await readCapped(req, MAX_ORDER_BYTES);
    let raw: unknown;
    try {
      raw = JSON.parse(text);
    } catch {
      throw new PublicHttpError("invalid_input");
    }
    const parsed = OrderInput.safeParse(raw);
    if (!parsed.success) throw new PublicHttpError("invalid_input");
    const o = parsed.data;
    if (!(await d.turnstile(o.turnstileToken))) {
      throw new PublicHttpError("bot_check_failed");
    }
    // Mobile networks put many people behind one IP: keep this loose.
    await limit(d, await ipKey(req, now), 30, 3600);
    await limit(d, "global:public-order", 5000, 3600);
    const b = await liveBusiness(d, o.slug);
    const phone = normalizePkPhone(o.customerPhone);
    if (!phone) throw new PublicHttpError("invalid_input");
    if (b.pausedUntil !== null && b.pausedUntil > now) {
      throw new PublicHttpError("paused");
    }
    if (o.deliveryType === "delivery" && !o.addressText) {
      throw new PublicHttpError("invalid_input");
    }
    if (o.windowStart && o.windowEnd && o.windowEnd <= o.windowStart) {
      throw new PublicHttpError("invalid_input");
    }

    // Prices come from the database only; anything sent is ignored.
    const products = new Map(
      (await d.store.publicProducts(b.id)).map((p) => [p.id, p]),
    );
    const lines = o.items.map((i) => {
      const p = products.get(i.productId);
      if (!p) throw new PublicHttpError("invalid_input");
      const v = i.variantId
        ? p.variants.find((x) => x.id === i.variantId)
        : undefined;
      if (p.variants.length > 0 ? !v : i.variantId !== undefined) {
        throw new PublicHttpError("invalid_input");
      }
      const unitPaisa = v?.pricePaisa ?? p.pricePaisa;
      return {
        productId: p.id,
        variantId: v?.id ?? null,
        name: p.name,
        variantName: v?.name ?? null,
        qty: i.qty,
        unitPaisa,
        linePaisa: unitPaisa * i.qty,
        note: i.note?.trim() || null,
      };
    });
    const subtotalPaisa = lines.reduce((s, l) => s + l.linePaisa, 0);
    const deliveryPaisa = o.deliveryType === "delivery"
      ? b.deliveryChargePaisa
      : 0;

    const problem = dateProblem(
      o.deliveryDate,
      now,
      b.settings,
      await d.store.bookings(b.id, o.deliveryDate),
    );
    if (problem) throw new PublicHttpError(problem);
    // Counted only for requests that would be created, so a customer fixing
    // a mistake (wrong day, missing address) doesn't use up their tries.
    await limit(d, `phone:${await sha256Hex(`${b.id}|${phone}`)}`, 10, 86400);
    await limit(d, `slug:${b.id}`, 200, 86400);

    const token = newStatusToken();
    const requestNumber = await d.store.createRequest(b.id, {
      customerName: o.customerName,
      customerPhone: phone,
      deliveryType: o.deliveryType,
      deliveryDate: o.deliveryDate,
      windowStart: o.windowStart ?? null,
      windowEnd: o.windowEnd ?? null,
      addressText: o.deliveryType === "delivery" ? o.addressText : null,
      items: o.items.map(({ productId, variantId, qty, note }) => ({
        productId,
        variantId: variantId ?? null,
        qty,
        note: note ?? null,
      })),
      priced: {
        lines,
        subtotalPaisa,
        deliveryPaisa,
        totalPaisa: subtotalPaisa + deliveryPaisa,
      },
      customerNote: o.customerNote || null,
    }, await sha256Hex(token));
    d.log("public-order", { businessId: b.id, status: "created" });
    return publicJson(
      {
        requestNumber,
        statusToken: token,
        totalPaisa: subtotalPaisa + deliveryPaisa,
        whatsappPhone: b.whatsappPhone,
      },
      201,
      cors,
    );
  });

// order-status (WEB-07) ------------------------------------------------------
async function requestForToken(
  d: PublicDeps,
  token: unknown,
): Promise<StatusRow> {
  if (typeof token !== "string" || !/^[A-Za-z0-9_-]{22}$/.test(token)) {
    throw new PublicHttpError("not_found");
  }
  const row = await d.store.requestByTokenHash(await sha256Hex(token));
  if (!row) throw new PublicHttpError("not_found");
  if (
    row.closedAt && d.now().getTime() - row.closedAt.getTime() > STATUS_TTL_MS
  ) {
    throw new PublicHttpError("not_found");
  }
  return row;
}

export const status = (req: Request, d: PublicDeps) =>
  wrap(req, d, "POST", async (cors) => {
    await limit(d, await ipKey(req, d.now()), 60, 3600);
    let token: unknown;
    try {
      token = (JSON.parse(await readCapped(req, 1024)) as { t?: unknown }).t;
    } catch {
      throw new PublicHttpError("not_found");
    }
    const r = await requestForToken(d, token);
    return publicJson(
      {
        requestNumber: r.requestNumber,
        status: r.status,
        businessName: r.businessName,
        deliveryType: r.deliveryType,
        deliveryDate: r.deliveryDate,
        priced: r.priced,
        hasProof: r.hasProof,
      },
      200,
      { ...cors, "cache-control": "no-store" },
    );
  });

// public-proof (WEB-05) ------------------------------------------------------
const isJpeg = (b: Uint8Array) =>
  b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff;
const isWebp = (b: Uint8Array) =>
  String.fromCharCode(...b.slice(0, 4)) === "RIFF" &&
  String.fromCharCode(...b.slice(8, 12)) === "WEBP";

export const proof = (req: Request, d: PublicDeps) =>
  wrap(req, d, "POST", async (cors) => {
    const type = req.headers.get("content-type") ?? "";
    if (type !== "image/jpeg" && type !== "image/webp") {
      throw new PublicHttpError("unsupported_media");
    }
    if (!(await d.turnstile(req.headers.get("x-turnstile") ?? undefined))) {
      throw new PublicHttpError("bot_check_failed");
    }
    await limit(d, await ipKey(req, d.now()), 10, 3600);
    const row = await requestForToken(d, req.headers.get("x-status-token"));
    if (row.status !== "new" || row.hasProof) {
      throw new PublicHttpError("not_found");
    }
    const declared = Number(req.headers.get("content-length") ?? "0");
    if (declared > MAX_PROOF_BYTES) {
      throw new PublicHttpError("payload_too_large");
    }
    const bytes = new Uint8Array(await req.arrayBuffer());
    if (bytes.byteLength > MAX_PROOF_BYTES) {
      throw new PublicHttpError("payload_too_large");
    }
    if (!(type === "image/jpeg" ? isJpeg(bytes) : isWebp(bytes))) {
      throw new PublicHttpError("unsupported_media");
    }
    const claimedRaw = req.headers.get("x-claimed-paisa");
    const claimed =
      claimedRaw && /^\d{1,9}$/.test(claimedRaw) && Number(claimedRaw) > 0
        ? Number(claimedRaw)
        : null;
    try {
      await d.store.saveProof(row, bytes, type, claimed);
    } catch {
      throw new PublicHttpError("not_found");
    }
    d.log("public-proof", { businessId: row.businessId, status: "stored" });
    return publicJson({ ok: true }, 201, cors);
  });
