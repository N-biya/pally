/**
 * Pally order page (WEB-03/05/07). No framework, no innerHTML: every
 * seller/product string goes in through textContent (SEC §11.7).
 */
import {
  addToBasket,
  type Line,
  lineKey,
  lineLabel,
  money,
  type Product,
  setQty,
  totals,
  unitPrice,
  waLink,
  whatsappText,
} from "./logic.ts";
import { STRINGS } from "./strings.ts";

type Cfg = { functionsUrl: string; turnstileSiteKey: string };
type Menu = {
  business: { name: string; intro: string; whatsappPhone: string | null; deliveryChargePaisa: number };
  paused: boolean;
  products: Product[];
  days: { date: string; full: boolean }[];
};
type Turnstile = { render(el: HTMLElement, o: Record<string, unknown>): string; reset(id: string): void };
const turnstileApi = () => (globalThis as unknown as { turnstile?: Turnstile }).turnstile;

const cfg = (globalThis as unknown as { PALLY: Cfg }).PALLY;
const app = document.getElementById("app")!;
let lang: "en" | "ur" = (sessionStorage.getItem("lang") as "en" | "ur") ?? "en";
const t = (k: keyof typeof STRINGS.en) => STRINGS[lang][k];
let menu: Menu | null = null;
let basket: Line[] = JSON.parse(sessionStorage.getItem("basket") ?? "[]");
const slug = location.pathname.split("/").filter(Boolean)[0] ?? "";

function el<K extends keyof HTMLElementTagNameMap>(
  tag: K,
  props: Partial<HTMLElementTagNameMap[K]> & { cls?: string } = {},
  ...kids: (Node | string)[]
): HTMLElementTagNameMap[K] {
  const e = document.createElement(tag);
  const { cls, ...rest } = props;
  if (cls) e.className = cls;
  Object.assign(e, rest);
  e.append(...kids);
  return e;
}
const show = (...nodes: Node[]) => app.replaceChildren(...nodes);
const save = () => sessionStorage.setItem("basket", JSON.stringify(basket));

async function call(path: string, init?: RequestInit) {
  const res = await fetch(`${cfg.functionsUrl}/${path}`, init);
  const body = await res.json().catch(() => ({}));
  return { ok: res.ok, body };
}

function errorText(code: string) {
  const k = `err_${code}` as keyof typeof STRINGS.en;
  return STRINGS[lang][k] ?? t("err_internal");
}

function setLang(l: "en" | "ur") {
  lang = l;
  sessionStorage.setItem("lang", l);
  document.documentElement.lang = l;
  document.documentElement.dir = l === "ur" ? "rtl" : "ltr";
  document.getElementById("lang")!.textContent = l === "ur" ? "English" : "اردو";
  route();
}


/** Cloudflare's human check in [box]; [onToken] gets "" when it lapses.
 * Returns a reset for after a failed send (tokens are single use). */
function humanCheck(box: HTMLElement, onToken: (tok: string) => void, onFail: () => void): () => void {
  let id = "";
  const start = Date.now();
  const tryRender = () => {
    const ts = turnstileApi();
    if (!box.isConnected || id) return;
    if (!ts) {
      if (Date.now() - start < 15000) setTimeout(tryRender, 200);
      else onFail();
      return;
    }
    id = ts.render(box, {
      sitekey: cfg.turnstileSiteKey,
      language: lang,
      callback: onToken,
      "expired-callback": () => onToken(""),
      "error-callback": () => { onToken(""); onFail(); },
    });
  };
  setTimeout(tryRender, 0);
  return () => { onToken(""); if (id) turnstileApi()?.reset(id); };
}

// Screens -----------------------------------------------------------------
function menuScreen() {
  const m = menu!;
  const nodes: Node[] = [];
  if (m.paused) nodes.push(el("p", { cls: "card", textContent: t("paused") }));
  for (const p of m.products) {
    const pick = el("select");
    for (const v of p.variants) pick.append(el("option", { value: v.id, textContent: `${v.name} · ${money(v.pricePaisa)}` }));
    const add = el("button", { textContent: t("add"), disabled: m.paused, type: "button" });
    add.onclick = () => {
      basket = addToBasket(basket, { productId: p.id, variantId: p.variants.length ? pick.value : undefined, qty: 1 });
      save();
      route();
    };
    nodes.push(el("div", { cls: "card" },
      p.imageUrl ? el("img", { src: p.imageUrl, alt: "", loading: "lazy", cls: "photo" }) : "",
      el("div", { cls: "row" }, el("strong", { textContent: lang === "ur" && p.nameUr ? p.nameUr : p.name }),
        p.variants.length ? "" : el("span", { cls: "money", textContent: money(p.pricePaisa) })),
      p.description ? el("p", { cls: "muted", textContent: p.description }) : "",
      p.variants.length ? pick : "", add));
  }
  if (!m.products.length) nodes.push(el("p", { cls: "muted", textContent: t("empty") }));
  if (basket.length) nodes.push(basketView(true));
  show(...nodes);
}

function basketView(withNext: boolean): HTMLElement {
  const m = menu!;
  const box = el("div", { cls: "card" }, el("h2", { textContent: t("yourOrder") }));
  for (const l of basket) {
    const minus = el("button", { textContent: "−", type: "button" });
    const plus = el("button", { textContent: "+", type: "button" });
    minus.onclick = () => { basket = setQty(basket, lineKey(l), l.qty - 1); save(); route(); };
    plus.onclick = () => { basket = setQty(basket, lineKey(l), l.qty + 1); save(); route(); };
    const p = m.products.find((x) => x.id === l.productId);
    box.append(el("div", { cls: "row" }, el("span", { textContent: lineLabel(l, m.products) }),
      el("span", { cls: "qty" }, minus, el("span", { cls: "ltr", textContent: String(l.qty) }), plus,
        el("span", { cls: "money", textContent: p ? money(unitPrice(p, l.variantId) * l.qty) : "" }))));
  }
  box.append(el("div", { cls: "row" }, el("strong", { textContent: t("subtotal") }),
    el("strong", { cls: "money", textContent: money(totals(basket, m.products, 0).subtotal) })));
  if (withNext && !m.paused) {
    const next = el("button", { cls: "primary", textContent: t("next"), type: "button" });
    next.onclick = () => { location.hash = "details"; };
    box.append(next);
  }
  if (m.business.whatsappPhone) {
    box.append(el("p", {}, el("a", {
      href: waLink(m.business.whatsappPhone, whatsappText(basket, m.products, m.business.name)),
      textContent: t("whatsapp"),
      rel: "noopener",
    })));
  }
  return box;
}

function detailsScreen() {
  const m = menu!;
  if (!basket.length) { location.hash = ""; return; }
  const field = (label: string, input: HTMLElement) => el("div", {}, el("label", { textContent: label }), input);
  const name = el("input", { maxLength: 60, autocomplete: "name" });
  const phone = el("input", { maxLength: 20, type: "tel", autocomplete: "tel", placeholder: "03xx xxxxxxx" });
  const type = el("select");
  type.append(el("option", { value: "delivery", textContent: t("delivery") }), el("option", { value: "pickup", textContent: t("pickup") }));
  const date = el("select");
  for (const d of m.days) date.append(el("option", { value: d.date, disabled: d.full, textContent: d.full ? `${d.date} · ${t("full")}` : d.date }));
  const address = el("textarea", { maxLength: 300, rows: 2 });
  const note = el("textarea", { maxLength: 500, rows: 2 });
  const consent = el("input", { type: "checkbox" });
  const error = el("p", { cls: "error" });
  const bot = el("div");
  let botToken = "";
  const place = el("button", { cls: "primary", textContent: t("place"), type: "button" });
  const resetBot = humanCheck(
    bot,
    (tok) => { botToken = tok; place.disabled = !tok; },
    () => { error.textContent = t("err_bot_check_failed"); },
  );
  place.disabled = true;
  const addrBox = field(t("address"), address);
  type.onchange = () => { addrBox.hidden = type.value !== "delivery"; };
  place.onclick = async () => {
    place.disabled = true;
    error.textContent = "";
    const { ok, body } = await call("public-order", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({
        slug,
        items: basket.map((l) => ({ productId: l.productId, ...(l.variantId ? { variantId: l.variantId } : {}), qty: l.qty })),
        deliveryType: type.value,
        deliveryDate: date.value,
        customerName: name.value,
        customerPhone: phone.value,
        ...(type.value === "delivery" ? { addressText: address.value } : {}),
        ...(note.value.trim() ? { customerNote: note.value } : {}),
        consent: consent.checked,
        ...(botToken ? { turnstileToken: botToken } : {}),
      }),
    });
    if (!ok) {
      error.textContent = errorText(body.code ?? "internal");
      // A used token can't be sent again: get a fresh check.
      resetBot();
      return;
    }
    basket = [];
    save();
    location.hash = `t=${body.statusToken}`;
  };
  show(basketView(false),
    el("div", { cls: "card" },
      field(t("name"), name), field(t("phone"), phone), field(t("type"), type), field(t("date"), date),
      addrBox, field(t("note"), note),
      el("label", {}, consent, ` ${t("consent").replace("{seller}", m.business.name)}`),
      bot, error, place));
}

async function statusScreen(token: string) {
  show(el("p", { cls: "muted", textContent: t("loading") }));
  const { ok, body } = await call("order-status", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ t: token }) });
  if (!ok) { show(el("p", { cls: "card", textContent: t("err_not_found") })); return; }
  const lines = (body.priced?.lines ?? []) as { name: string; variantName: string | null; qty: number; linePaisa: number }[];
  const card = el("div", { cls: "card" },
    el("h2", { textContent: `${t("request")} #${body.requestNumber} · ${body.businessName}` }),
    el("p", { textContent: STRINGS[lang][`st_${body.status}` as keyof typeof STRINGS.en] ?? body.status }),
    ...lines.map((l) => el("div", { cls: "row" }, el("span", { textContent: `${l.qty} × ${l.name}${l.variantName ? ` (${l.variantName})` : ""}` }), el("span", { cls: "money", textContent: money(l.linePaisa) }))),
    el("div", { cls: "row" }, el("strong", { textContent: t("total") }), el("strong", { cls: "money", textContent: money(body.priced?.totalPaisa ?? 0) })),
    el("p", { cls: "muted", textContent: t("bookmark") }));
  const nodes: Node[] = [card];
  if (body.status === "new" && !body.hasProof) nodes.push(proofForm(token));
  show(...nodes);
}

/** Re-encodes the screenshot through a canvas (strips EXIF), ≤ 1280 px. */
async function reencode(file: File): Promise<Blob> {
  const img = await createImageBitmap(file);
  const scale = Math.min(1, 1280 / Math.max(img.width, img.height));
  const c = el("canvas", { width: Math.round(img.width * scale), height: Math.round(img.height * scale) });
  c.getContext("2d")!.drawImage(img, 0, 0, c.width, c.height);
  return await new Promise((r) => c.toBlob((b) => r(b!), "image/jpeg", 0.8));
}

function proofForm(token: string) {
  const file = el("input", { type: "file", accept: "image/*" });
  const amount = el("input", { type: "number", min: "1", inputMode: "numeric" });
  const msg = el("p");
  const send = el("button", { cls: "primary", textContent: t("sendProof"), type: "button", disabled: true });
  const bot = el("div");
  let botToken = "";
  const resetBot = humanCheck(
    bot,
    (tok) => { botToken = tok; send.disabled = !tok; },
    () => { msg.textContent = t("err_bot_check_failed"); },
  );
  send.onclick = async () => {
    if (!file.files?.[0]) return;
    send.disabled = true;
    const blob = await reencode(file.files[0]);
    const rupees = Number(amount.value);
    const { ok, body } = await call("public-proof", {
      method: "POST",
      headers: { "content-type": "image/jpeg", "x-status-token": token, "x-turnstile": botToken, ...(rupees > 0 ? { "x-claimed-paisa": String(Math.round(rupees * 100)) } : {}) },
      body: blob,
    });
    msg.textContent = ok ? t("proofSent") : errorText(body.code ?? "internal");
    if (ok) statusScreen(token);
    else resetBot();
  };
  return el("div", { cls: "card" }, el("h2", { textContent: t("proofTitle") }), file,
    el("label", { textContent: t("amountPaid") }), amount, bot, msg, send);
}

// Routing -----------------------------------------------------------------
async function route() {
  const hash = location.hash.slice(1);
  if (hash.startsWith("t=")) return statusScreen(hash.slice(2));
  if (!slug) return show(el("p", { cls: "card", textContent: t("err_not_found") }));
  if (!menu) {
    const { ok, body } = await call(`public-menu?slug=${encodeURIComponent(slug)}`);
    if (!ok) return show(el("p", { cls: "card", textContent: errorText(body.code ?? "not_found") }));
    menu = body as Menu;
    document.title = menu.business.name;
    document.getElementById("title")!.textContent = menu.business.name;
    document.getElementById("intro")!.textContent = menu.business.intro;
  }
  if (hash === "details") return detailsScreen();
  menuScreen();
}

document.getElementById("lang")!.onclick = () => setLang(lang === "en" ? "ur" : "en");
addEventListener("hashchange", route);
setLang(lang);
