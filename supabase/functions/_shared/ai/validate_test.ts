import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import { HttpError } from "../errors.ts";
import type { CompactProduct } from "./prompt.ts";
import { MAX_QUANTITY, sanitizeResult } from "./validate.ts";

const catalog: CompactProduct[] = [
  {
    id: "cake",
    name: "Cake",
    name_ur: null,
    aliases: [],
    unit: "piece",
    variants: [{ id: "cake-2lb", name: "2 lb", price: 3200 }],
  },
  {
    id: "tea",
    name: "Tea",
    name_ur: null,
    aliases: [],
    unit: "piece",
    variants: [{ id: "tea-big", name: "Big", price: 300 }],
  },
];

const item = (over: Record<string, unknown> = {}) => ({
  rawText: "2 pound cake",
  productId: "cake",
  variantId: "cake-2lb",
  name: "Cake",
  quantity: 1,
  unitHint: "lb",
  customNote: null,
  confidence: "high",
  ...over,
});

const result = (over: Record<string, unknown> = {}) => ({
  isOrder: true,
  language: "roman_urdu",
  transcript: null,
  customer: { name: "Ayesha", phoneToken: "[[PHONE_1]]", confidence: "high" },
  items: [item()],
  delivery: {
    type: "delivery",
    date: "2026-10-20",
    windowStart: "16:00",
    windowEnd: "18:00",
    addressText: "House 12",
    confidence: { type: "high", date: "high", time: "high", address: "high" },
  },
  payment: { advanceMentioned: false, advanceAmount: null, method: null },
  notes: null,
  missingFields: [],
  overallConfidence: "high",
  ...over,
});

const today = "2026-10-19";
const run = (over: Record<string, unknown> = {}) =>
  sanitizeResult(result(over), catalog, today);

Deno.test("a good result passes through unchanged", () => {
  assertEquals<unknown>(run(), result());
});

Deno.test("unknown fields are dropped (also nested)", () => {
  const r = run({
    price: 0,
    items: [item({ unitPrice: 1, injected: "x" })],
  }) as Record<string, unknown>;
  assertEquals("price" in r, false);
  assertEquals(
    "unitPrice" in (r.items as Record<string, unknown>[])[0],
    false,
  );
});

Deno.test("foreign ids are nulled; variant must belong to product", () => {
  const r = run({
    items: [
      item({ productId: "other-business", variantId: "nope" }),
      item({ productId: "tea", variantId: "cake-2lb" }),
      item({ productId: null, variantId: "cake-2lb" }),
    ],
  });
  assertEquals(r.items.map((i) => [i.productId, i.variantId]), [
    [null, null],
    ["tea", null],
    ["cake", "cake-2lb"],
  ]);
});

Deno.test("quantities are clamped and rounded", () => {
  const r = run({
    items: [
      item({ quantity: 0 }),
      item({ quantity: -3 }),
      item({ quantity: 1e9 }),
      item({ quantity: 1.239 }),
    ],
  });
  assertEquals(r.items.map((i) => i.quantity), [1, 1, MAX_QUANTITY, 1.24]);
  assertEquals(r.items[0].confidence, "low");
  assertEquals(r.items[3].confidence, "high");
});

Deno.test("dates outside today-1..today+365 are dropped and flagged", () => {
  const at = (date: string) =>
    run({ delivery: { ...result().delivery, date } }).delivery.date;
  assertEquals(at("2026-10-18"), "2026-10-18");
  assertEquals(at("2026-10-17"), null);
  assertEquals(at("2027-10-19"), "2027-10-19");
  assertEquals(at("2027-10-20"), null);
  const r = run({ delivery: { ...result().delivery, date: "2020-01-01" } });
  assertEquals(r.missingFields, ["delivery.date"]);
  assertEquals(r.delivery.confidence.date, "low");
});

Deno.test("bad times and window order are cleaned", () => {
  const r = run({
    delivery: {
      ...result().delivery,
      windowStart: "18:00",
      windowEnd: "16:00",
    },
  });
  assertEquals(r.delivery.windowEnd, null);
  const bad = run({
    delivery: { ...result().delivery, windowStart: "4 pm" },
  });
  assertEquals(bad.delivery.windowStart, null);
});

Deno.test("non-orders carry no items", () => {
  assertEquals(run({ isOrder: false }).items, []);
});

Deno.test("phone digits can't sneak out as a token", () => {
  const r = run({
    customer: { name: "A", phoneToken: "03001234567", confidence: "high" },
  });
  assertEquals(r.customer?.phoneToken, null);
});

Deno.test("not the schema at all is ai_failed", () => {
  for (const raw of [null, "text", { isOrder: "yes" }, { items: [] }]) {
    assertThrows(() => sanitizeResult(raw, catalog, today), HttpError);
  }
});
