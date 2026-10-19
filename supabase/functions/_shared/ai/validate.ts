import { HttpError } from "../errors.ts";
import { ParseResult } from "../schemas.ts";
import type { CompactProduct } from "./prompt.ts";

export const MAX_QUANTITY = 10_000;

const addDays = (day: string, n: number) =>
  new Date(Date.parse(`${day}T00:00:00Z`) + n * 86_400_000)
    .toISOString()
    .slice(0, 10);

/**
 * AI-05 (ARCH §6.3 step 6, SEC §6): schema-validate the model's JSON
 * (unknown fields dropped), then make it safe to show:
 * - ids not in this business's catalog are nulled (a variant must belong
 *   to its product; a lone valid variant brings its product);
 * - quantities clamped to 0 < q ≤ 10,000, two decimals;
 * - delivery date kept only within today −1 … today +365;
 * - a window end before its start is dropped;
 * - non-orders carry no items.
 * Anything that isn't the schema at all is `ai_failed`.
 */
export function sanitizeResult(
  raw: unknown,
  catalog: CompactProduct[],
  today: string,
): ParseResult {
  const parsed = ParseResult.safeParse(raw);
  if (!parsed.success) throw new HttpError("ai_failed");
  const r = parsed.data;
  const missing = new Set(r.missingFields);

  const products = new Map(catalog.map((p) => [p.id, p]));
  const variantOwner = new Map<string, string>();
  for (const p of catalog) {
    for (const v of p.variants) variantOwner.set(v.id, p.id);
  }

  const items = r.isOrder
    ? r.items.map((i) => {
      let productId = i.productId && products.has(i.productId)
        ? i.productId
        : null;
      let variantId = i.variantId && variantOwner.has(i.variantId)
        ? i.variantId
        : null;
      if (variantId) {
        const owner = variantOwner.get(variantId)!;
        if (productId === null) productId = owner;
        else if (owner !== productId) variantId = null;
      }
      let { quantity, confidence } = i;
      if (!Number.isFinite(quantity) || quantity <= 0) {
        quantity = 1;
        confidence = "low";
      } else if (quantity > MAX_QUANTITY) {
        quantity = MAX_QUANTITY;
        confidence = "low";
      }
      quantity = Math.max(0.01, Math.round(quantity * 100) / 100);
      return { ...i, productId, variantId, quantity, confidence };
    })
    : [];

  const d = r.delivery;
  let { date, windowEnd } = d;
  const conf = { ...d.confidence };
  if (date && (date < addDays(today, -1) || date > addDays(today, 365))) {
    date = null;
    conf.date = "low";
    missing.add("delivery.date");
  }
  if (d.windowStart && windowEnd && windowEnd <= d.windowStart) {
    windowEnd = null;
  }

  return {
    ...r,
    items,
    delivery: { ...d, date, windowEnd, confidence: conf },
    missingFields: [...missing],
  };
}
