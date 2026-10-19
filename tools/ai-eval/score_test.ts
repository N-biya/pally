import { assertEquals } from "jsr:@std/assert@1";
import { type Actual, fieldAccuracy, report, scoreCase } from "./score.ts";

const actual = (over: Partial<Actual> = {}): Actual => ({
  isOrder: true,
  items: [{ productId: "cake", variantId: "cake-2lb", quantity: 1 }],
  delivery: {
    type: "delivery",
    date: "2026-10-20",
    windowStart: "17:00",
    windowEnd: null,
    addressText: "House 12, DHA Phase 5",
  },
  payment: null,
  customer: null,
  ...over,
});

Deno.test("only expected fields are scored", () => {
  const f = scoreCase(
    { isOrder: true, delivery: { date: "2026-10-20", address: "dha" } },
    actual(),
  );
  assertEquals(f.map((x) => [x.field, x.ok]), [
    ["isOrder", true],
    ["delivery.date", true],
    ["delivery.address", true],
  ]);
});

Deno.test("items match by product, then score variant and quantity", () => {
  const f = scoreCase(
    {
      isOrder: true,
      items: [
        { productId: "tea", variantId: null, quantity: 2 },
        { productId: "cake", variantId: "cake-2lb", quantity: 2 },
      ],
    },
    actual({
      items: [
        { productId: "cake", variantId: "cake-2lb", quantity: 1 },
        { productId: "tea", variantId: null, quantity: 2 },
      ],
    }),
  );
  const bad = f.filter((x) => !x.ok).map((x) => x.field);
  assertEquals(bad, ["items.quantity"]); // the cake quantity
});

Deno.test("a non-order only scores isOrder", () => {
  assertEquals(scoreCase({ isOrder: false }, actual()).length, 1);
});

Deno.test("report lists accuracy, precision/recall and misses", () => {
  const c = {
    id: "x1",
    catalog: "bakery",
    today: "2026-10-19",
    input: { inputType: "text" as const, text: "secret customer text" },
    expect: { isOrder: true, delivery: { date: "2026-10-21" } },
    tags: ["en"],
  };
  const outcomes = [{ case: c, fields: scoreCase(c.expect, actual()) }];
  assertEquals(fieldAccuracy(outcomes), 0.5);
  const md = report(outcomes, {
    model: "m",
    promptVersion: "p",
    date: "2026-10-19",
    skipped: [],
  });
  assertEquals(md.includes("Field accuracy: 50.0%"), true);
  assertEquals(md.includes("`x1` delivery.date"), true);
  assertEquals(md.includes("secret customer text"), false);
});
