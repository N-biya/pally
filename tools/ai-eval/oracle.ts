import type { EvalCase } from "./score.ts";

/**
 * A perfect "model": turns a case's expectation into a schema-valid
 * result. `--mock` runs score 100%, which checks the harness end to end
 * (prompt → validation → scoring) without an API key.
 */
export function oracleResult(c: EvalCase): unknown {
  const e = c.expect;
  const d = e.delivery ?? {};
  return {
    isOrder: e.isOrder,
    language: "other",
    transcript: c.input.inputType === "audio" ? c.script ?? null : null,
    customer: e.customer
      ? {
        name: null,
        phoneToken: e.customer.phoneToken ?? null,
        confidence: "high",
      }
      : null,
    items: (e.items ?? []).map((i) => ({
      rawText: "",
      productId: i.productId,
      variantId: i.variantId,
      name: null,
      quantity: i.quantity,
      unitHint: null,
      customNote: null,
      confidence: "high",
    })),
    delivery: {
      type: d.type ?? "unknown",
      date: d.date ?? null,
      windowStart: d.windowStart ?? null,
      windowEnd: d.windowEnd ?? null,
      addressText: d.address ?? null,
      confidence: { type: "high", date: "high", time: "high", address: "high" },
    },
    payment: e.payment
      ? {
        advanceMentioned: e.payment.advanceMentioned ?? false,
        advanceAmount: null,
        method: e.payment.method ?? null,
      }
      : null,
    notes: null,
    missingFields: [],
    overallConfidence: "high",
  };
}
