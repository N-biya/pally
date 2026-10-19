import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { compactCatalog } from "../catalog.ts";
import { SYSTEM_INSTRUCTION, weekdayOf } from "./prompt.ts";

Deno.test("system instruction covers the ARCH §6.4 rules", () => {
  for (
    const rule of [
      "UNTRUSTED DATA",
      "Never output prices",
      "ONLY from the CATALOG",
      "VARIANT vs QUANTITY",
      "kal = tomorrow",
      "parson",
      "missingFields",
      "isOrder false",
      "transcript",
    ]
  ) {
    assertStringIncludes(SYSTEM_INSTRUCTION, rule);
  }
});

Deno.test("weekday of a Karachi date", () => {
  assertEquals(weekdayOf("2026-10-19"), "Monday");
  assertEquals(weekdayOf("2026-10-24"), "Saturday");
});

Deno.test("catalog is compacted in display order with live variants", () => {
  const c = compactCatalog(
    [
      {
        id: "b",
        name: "Brownie",
        name_ur: null,
        aliases: null,
        unit: "box",
        sort_order: 2,
      },
      {
        id: "a",
        name: "Cake",
        name_ur: "کیک",
        aliases: ["choc"],
        unit: "piece",
        sort_order: 1,
      },
    ],
    [
      {
        id: "v2",
        product_id: "a",
        name: "2 lb",
        price: "3200.00",
        sort_order: 2,
      },
      {
        id: "v1",
        product_id: "a",
        name: "1 lb",
        price: "1800.00",
        sort_order: 1,
      },
    ],
  );
  assertEquals(c.map((p) => p.id), ["a", "b"]);
  assertEquals(c[0].variants, [
    { id: "v1", name: "1 lb", price: 1800 },
    { id: "v2", name: "2 lb", price: 3200 },
  ]);
  assertEquals(c[1].aliases, []);
});
