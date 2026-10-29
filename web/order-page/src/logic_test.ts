import { assertEquals } from "jsr:@std/assert@1";
import { addToBasket, detailsProblem, money, sentText, setQty, statusUrl, totals, waLink, whatsappText } from "./logic.ts";

const products = [
  { id: "c", name: "Cake", nameUr: null, description: null, pricePaisa: 0, variants: [{ id: "v", name: "2 lb", pricePaisa: 300000 }] },
  { id: "b", name: "Brownies", nameUr: null, description: null, pricePaisa: 120000, variants: [] },
];

Deno.test("basket adds, merges and removes", () => {
  let b = addToBasket([], { productId: "c", variantId: "v", qty: 1 });
  b = addToBasket(b, { productId: "c", variantId: "v", qty: 1 });
  b = addToBasket(b, { productId: "b", qty: 1 });
  assertEquals(b.map((l) => l.qty), [2, 1]);
  assertEquals(totals(b, products, 20000), { subtotal: 720000, total: 740000 });
  b = setQty(b, "b:", 0);
  assertEquals(b.length, 1);
});

Deno.test("money and WhatsApp text", () => {
  assertEquals(money(720000), "Rs 7,200");
  const text = whatsappText([{ productId: "c", variantId: "v", qty: 2 }], products, "Bia Bakes");
  assertEquals(text, "Hi Bia Bakes, I'd like to order:\n- 2 × Cake (2 lb)");
  assertEquals(waLink("+92 300 1112222", "hi"), "https://wa.me/923001112222?text=hi");
});

Deno.test("details are checked before sending", () => {
  const ok = { name: "Sana", phone: "0300 1234567", delivery: true, address: "House 1", consent: true };
  assertEquals(detailsProblem(ok), null);
  assertEquals(detailsProblem({ ...ok, name: " " }), "name");
  assertEquals(detailsProblem({ ...ok, phone: "12345" }), "phone");
  assertEquals(detailsProblem({ ...ok, phone: "+92 300 1234567" }), null);
  assertEquals(detailsProblem({ ...ok, address: "" }), "address");
  assertEquals(detailsProblem({ ...ok, delivery: false, address: "" }), null);
  assertEquals(detailsProblem({ ...ok, consent: false }), "consent");
});

Deno.test("status link and seller message", () => {
  const link = statusUrl("https://pally-order.pages.dev", "bia-bakes", "abc");
  assertEquals(link, "https://pally-order.pages.dev/bia-bakes#t=abc");
  assertEquals(sentText("Bia", 7, link).includes(link), true);
});
