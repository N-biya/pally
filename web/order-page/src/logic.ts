/** Pure order-page logic (tested): basket, totals, money, WhatsApp text. */
export type Variant = { id: string; name: string; pricePaisa: number };
export type Product = {
  id: string;
  name: string;
  nameUr: string | null;
  description: string | null;
  pricePaisa: number;
  imageUrl?: string | null;
  variants: Variant[];
};
export type Line = { productId: string; variantId?: string; qty: number };

export const lineKey = (l: Line) => `${l.productId}:${l.variantId ?? ""}`;

export function addToBasket(basket: Line[], line: Line): Line[] {
  const i = basket.findIndex((l) => lineKey(l) === lineKey(line));
  if (i < 0) return [...basket, line];
  const next = [...basket];
  next[i] = { ...next[i], qty: Math.min(999, next[i].qty + line.qty) };
  return next;
}

export function setQty(basket: Line[], key: string, qty: number): Line[] {
  return qty <= 0
    ? basket.filter((l) => lineKey(l) !== key)
    : basket.map((l) => lineKey(l) === key ? { ...l, qty: Math.min(999, qty) } : l);
}

export function unitPrice(p: Product, variantId?: string): number {
  return p.variants.find((v) => v.id === variantId)?.pricePaisa ?? p.pricePaisa;
}

/** Display only: the server recomputes every price. */
export function totals(
  basket: Line[],
  products: Product[],
  deliveryPaisa: number,
): { subtotal: number; total: number } {
  const byId = new Map(products.map((p) => [p.id, p]));
  const subtotal = basket.reduce((s, l) => {
    const p = byId.get(l.productId);
    return p ? s + unitPrice(p, l.variantId) * l.qty : s;
  }, 0);
  return { subtotal, total: subtotal + deliveryPaisa };
}

export const money = (paisa: number) =>
  `Rs ${Math.round(paisa / 100).toLocaleString("en-US")}`;

export function lineLabel(l: Line, products: Product[]): string {
  const p = products.find((x) => x.id === l.productId);
  if (!p) return "";
  const v = p.variants.find((x) => x.id === l.variantId);
  return v ? `${p.name} (${v.name})` : p.name;
}

/** "Order on WhatsApp instead": the basket as a message. */
export function whatsappText(
  basket: Line[],
  products: Product[],
  business: string,
): string {
  return [
    `Hi ${business}, I'd like to order:`,
    ...basket.map((l) => `- ${l.qty} × ${lineLabel(l, products)}`),
  ].join("\n");
}

export const waLink = (phone: string, text: string) =>
  `https://wa.me/${phone.replace(/\D/g, "")}?text=${encodeURIComponent(text)}`;

/** Mirrors the server's Pakistani mobile check (03xx xxxxxxx, +92…). */
export function isPkMobile(raw: string): boolean {
  let d = raw.replace(/[\s\-()]/g, "");
  if (d.startsWith("+")) d = d.slice(1);
  if (d.startsWith("0092")) d = d.slice(2);
  if (d.startsWith("92")) d = d.slice(2);
  else if (d.startsWith("0")) d = d.slice(1);
  return /^3\d{9}$/.test(d);
}

export type DetailsProblem = "name" | "phone" | "address" | "consent";

/** First thing to fix before sending, checked in form order. */
export function detailsProblem(f: {
  name: string;
  phone: string;
  delivery: boolean;
  address: string;
  consent: boolean;
}): DetailsProblem | null {
  if (!f.name.trim()) return "name";
  if (!isPkMobile(f.phone)) return "phone";
  if (f.delivery && !f.address.trim()) return "address";
  if (!f.consent) return "consent";
  return null;
}

/** The customer's private status link for a request. */
export const statusUrl = (origin: string, slug: string, token: string) =>
  `${origin}/${slug}#t=${token}`;

/** Message to the seller after a request, carrying the status link so it
 * also stays in the customer's own chat. */
export const sentText = (business: string, requestNumber: number, link: string) =>
  `Hi ${business}, I just sent order request #${requestNumber} from your order page.\n${link}`;
