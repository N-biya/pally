import { assert, assertEquals } from "jsr:@std/assert@1";
import { dateProblem, earliestDay, openDays } from "./capacity.ts";
import { normalizePkPhone, sha256Hex } from "./public.ts";
import { menu, order, proof, status } from "./public_handlers.ts";
import type {
  PublicBusiness,
  PublicProduct,
  PublicStore,
  StatusRow,
} from "./public_store.ts";

// Sat 24 Oct 2026, 10:00 Karachi.
const now = new Date("2026-10-24T05:00:00Z");
const ORIGIN = "https://pally-order.pages.dev";
const P1 = "11111111-1111-4111-8111-111111111111";
const V1 = "22222222-2222-4222-8222-222222222222";
const P2 = "33333333-3333-4333-8333-333333333333";

function backend(over: Partial<PublicBusiness> = {}) {
  const business: PublicBusiness = {
    id: "biz-1",
    name: "Bia Bakes",
    enabled: true,
    pausedUntil: null,
    settings: { intro: "Fresh cakes", maxPerDay: 3 },
    deliveryChargePaisa: 20000,
    whatsappPhone: "+923001112222",
    ...over,
  };
  const products: PublicProduct[] = [
    {
      id: P1,
      name: "Cake",
      nameUr: null,
      description: null,
      unit: "piece",
      unitLabel: null,
      pricePaisa: 0,
      imageUrl: null,
      variants: [{ id: V1, name: "2 lb", pricePaisa: 300000 }],
    },
    {
      id: P2,
      name: "Brownies",
      nameUr: null,
      description: null,
      unit: "box",
      unitLabel: null,
      pricePaisa: 120000,
      imageUrl: null,
      variants: [],
    },
  ];
  const created: Record<string, unknown>[] = [];
  const hits = new Map<string, number>();
  const logs: Record<string, unknown>[] = [];
  const requests = new Map<string, StatusRow>();
  let globalOn = true;
  const store: PublicStore = {
    globalEnabled: () => Promise.resolve(globalOn),
    businessBySlug: (s) => Promise.resolve(s === "bia-bakes" ? business : null),
    publicProducts: () => Promise.resolve(products),
    bookings: (_b, day) => Promise.resolve(day === "2026-10-27" ? 3 : 0),
    hit: (k, max) => {
      const n = (hits.get(k) ?? 0) + 1;
      hits.set(k, n);
      return Promise.resolve(n <= max);
    },
    createRequest: async (_b, row, hash) => {
      created.push(row);
      requests.set(hash, {
        requestId: "33333333-0000-4000-8000-000000000001",
        businessId: "biz-1",
        requestNumber: created.length,
        status: "new",
        closedAt: null,
        createdAt: now,
        deliveryType: String(row.deliveryType),
        deliveryDate: String(row.deliveryDate),
        priced: row.priced,
        businessName: "Bia Bakes",
        hasProof: false,
      });
      return await Promise.resolve(created.length);
    },
    requestByTokenHash: (h) => Promise.resolve(requests.get(h) ?? null),
    saveProof: (row) => {
      if (row.hasProof) return Promise.reject(new Error("used"));
      row.hasProof = true;
      return Promise.resolve();
    },
  };
  return {
    store,
    created,
    logs,
    requests,
    setGlobal: (v: boolean) => (globalOn = v),
    deps: (bot = true) => ({
      store,
      now: () => now,
      log: (_e: string, f: Record<string, unknown>) => void logs.push(f),
      turnstile: () => Promise.resolve(bot),
      origins: [ORIGIN],
    }),
  };
}

const goodOrder = {
  slug: "bia-bakes",
  items: [{ productId: P1, variantId: V1, qty: 2 }, { productId: P2, qty: 1 }],
  deliveryType: "delivery",
  deliveryDate: "2026-10-26",
  customerName: "Sana",
  customerPhone: "0300 1234567",
  addressText: "House 12, DHA",
  consent: true,
  turnstileToken: "ok",
};

const post = (url: string, body: unknown, headers: HeadersInit = {}) =>
  new Request(url, {
    method: "POST",
    body: typeof body === "string" ? body : JSON.stringify(body),
    headers: { origin: ORIGIN, "content-type": "application/json", ...headers },
  });
const placeOrder = (b: ReturnType<typeof backend>, body: unknown, bot = true) =>
  order(post("https://f/public-order", body), b.deps(bot));
const codeOf = async (r: Response) =>
  ((await r.json()) as { code: string }).code;

Deno.test("capacity: notice, cutoff, closed days, full days", () => {
  assertEquals(earliestDay(now, {}), "2026-10-24");
  assertEquals(earliestDay(now, { cutoff: "09:00" }), "2026-10-25");
  assertEquals(earliestDay(now, { minNoticeHours: 48 }), "2026-10-26");
  assertEquals(dateProblem("2026-10-23", now, {}, 0), "too_soon");
  assertEquals(dateProblem("2027-01-01", now, {}, 0), "too_far");
  assertEquals(
    dateProblem("2026-10-25", now, { closedDates: ["2026-10-25"] }, 0),
    "closed",
  );
  // 26 Oct 2026 is a Monday.
  assertEquals(
    dateProblem("2026-10-26", now, { closedWeekdays: [1] }, 0),
    "closed",
  );
  assertEquals(
    dateProblem("2026-10-26", now, { maxPerDay: 2 }, 2),
    "slot_full",
  );
  const days = openDays(now, { closedWeekdays: [7] }, () => 0, 7);
  assert(!days.some((d) => d.date === "2026-10-25"), "Sunday closed");
});

Deno.test("phones normalise to E.164 Pakistani mobiles", () => {
  assertEquals(normalizePkPhone("0300 1234567"), "+923001234567");
  assertEquals(normalizePkPhone("+92 300-1234567"), "+923001234567");
  assertEquals(normalizePkPhone("042 1234567"), null);
});

Deno.test("menu: public fields only, cached, CORS for the page origin", async () => {
  const b = backend();
  const res = await menu(
    new Request("https://f/public-menu?slug=bia-bakes", {
      headers: { origin: ORIGIN },
    }),
    b.deps(),
  );
  assertEquals(res.status, 200);
  assertEquals(res.headers.get("cache-control"), "public, max-age=60");
  assertEquals(res.headers.get("access-control-allow-origin"), ORIGIN);
  const body = await res.json();
  assertEquals(body.business.name, "Bia Bakes");
  assertEquals(body.products.length, 2);
  assertEquals(body.paused, false);
  assert(!JSON.stringify(body).includes("biz-1"), "no internal business id");
  assert(
    body.days.some((d: { date: string; full: boolean }) =>
      d.date === "2026-10-27" && d.full
    ),
  );
});

Deno.test("menu: unknown and disabled slugs look the same", async () => {
  const get = (b: ReturnType<typeof backend>, slug: string) =>
    menu(new Request(`https://f/public-menu?slug=${slug}`), b.deps());
  const unknown = await get(backend(), "nobody-here");
  const disabled = await get(backend({ enabled: false }), "bia-bakes");
  assertEquals([unknown.status, await unknown.text()], [
    disabled.status,
    await disabled.text(),
  ]);
  assertEquals((await get(backend(), "Bad Slug")).status, 404);
});

Deno.test("menu: other origins get no CORS; paused flag shown", async () => {
  const b = backend({ pausedUntil: new Date("2026-10-30T00:00:00Z") });
  const res = await menu(
    new Request("https://f/public-menu?slug=bia-bakes", {
      headers: { origin: "https://evil.example" },
    }),
    b.deps(),
  );
  assertEquals(res.headers.get("access-control-allow-origin"), null);
  assertEquals((await res.json()).paused, true);
});

Deno.test("order: priced on the server; tampered prices ignored", async () => {
  const b = backend();
  const res = await placeOrder(b, {
    ...goodOrder,
    items: [{ productId: P1, variantId: V1, qty: 2 }],
  });
  assertEquals(res.status, 201);
  const body = await res.json();
  assertEquals(body.totalPaisa, 600000 + 20000);
  assert(/^[A-Za-z0-9_-]{22}$/.test(body.statusToken));
  const row = b.created[0];
  assertEquals(row.customerPhone, "+923001234567");
  // Extra fields (like a price) are rejected outright.
  const tampered = await placeOrder(backend(), {
    ...goodOrder,
    items: [{ productId: P1, variantId: V1, qty: 2, unitPaisa: 1 }],
  });
  assertEquals(await codeOf(tampered), "invalid_input");
});

Deno.test("order: every rejection in SEC §11.9", async () => {
  const cases: [
    string,
    unknown,
    string,
    (b: ReturnType<typeof backend>) => void,
  ][] = [
    ["no bot token", goodOrder, "bot_check_failed", () => {}],
    [
      "unknown slug",
      { ...goodOrder, slug: "nobody-here" },
      "not_found",
      () => {},
    ],
    [
      "hidden product",
      {
        ...goodOrder,
        items: [{ productId: "44444444-4444-4444-8444-444444444444", qty: 1 }],
      },
      "invalid_input",
      () => {},
    ],
    [
      "variant missing",
      { ...goodOrder, items: [{ productId: P1, qty: 1 }] },
      "invalid_input",
      () => {},
    ],
    [
      "full day",
      { ...goodOrder, deliveryDate: "2026-10-27" },
      "slot_full",
      () => {},
    ],
    [
      "past day",
      { ...goodOrder, deliveryDate: "2026-10-20" },
      "too_soon",
      () => {},
    ],
    ["no consent", { ...goodOrder, consent: false }, "invalid_input", () => {}],
    ["unknown field", { ...goodOrder, admin: true }, "invalid_input", () => {}],
    [
      "bad phone",
      { ...goodOrder, customerPhone: "12345" },
      "invalid_input",
      () => {},
    ],
    [
      "delivery without address",
      { ...goodOrder, addressText: undefined },
      "invalid_input",
      () => {},
    ],
    [
      "qty 0",
      { ...goodOrder, items: [{ productId: P2, qty: 0 }] },
      "invalid_input",
      () => {},
    ],
    ["global off", goodOrder, "unavailable", (b) => b.setGlobal(false)],
  ];
  for (const [label, body, code, setup] of cases) {
    const b = backend();
    setup(b);
    const res = await placeOrder(b, body, label !== "no bot token");
    assertEquals(await codeOf(res), code, label);
    assertEquals(b.created.length, 0, label);
  }
  const paused = backend({ pausedUntil: new Date("2026-10-30T00:00:00Z") });
  assertEquals(await codeOf(await placeOrder(paused, goodOrder)), "paused");
  const disabled = backend({ enabled: false });
  assertEquals(
    await codeOf(await placeOrder(disabled, goodOrder)),
    "not_found",
  );
  const big = await placeOrder(backend(), "x".repeat(17 * 1024));
  assertEquals(big.status, 413);
});

Deno.test("order: per-phone and per-IP rate limits", async () => {
  const b = backend({ settings: {} });
  const codes: number[] = [];
  // A rejected try (closed day) doesn't count against the phone.
  codes.push(
    (await placeOrder(b, { ...goodOrder, deliveryDate: "2020-01-01" })).status,
  );
  for (let i = 0; i < 11; i++) {
    codes.push((await placeOrder(b, goodOrder)).status);
  }
  assertEquals(codes, [409, ...Array(10).fill(201), 429]);
  const c = backend({ settings: {} });
  const ip: number[] = [];
  for (let i = 0; i < 31; i++) {
    ip.push(
      (await placeOrder(c, {
        ...goodOrder,
        customerPhone: `030012345${String(i).padStart(2, "0")}`,
      })).status,
    );
  }
  assertEquals(ip.at(-1), 429);
});

Deno.test("logs never contain customer details", async () => {
  const b = backend();
  await placeOrder(b, goodOrder);
  const text = JSON.stringify(b.logs);
  for (const pii of ["Sana", "1234567", "DHA", "House"]) {
    assert(!text.includes(pii), pii);
  }
});

Deno.test("status: by token only; random tokens not found; expires", async () => {
  const b = backend();
  const { statusToken } = await (await placeOrder(b, goodOrder)).json();
  const ask = (t: string) =>
    status(post("https://f/order-status", { t }), b.deps());
  const ok = await ask(statusToken);
  assertEquals(ok.status, 200);
  const body = await ok.text();
  for (const pii of ["1234567", "DHA", "Sana"]) {
    assert(!body.includes(pii), pii);
  }
  for (let i = 0; i < 10_000; i++) {
    const t = btoa(
      String.fromCharCode(...crypto.getRandomValues(new Uint8Array(16))),
    )
      .replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
    // Bypass the IP limit for the bulk check: ask the store directly.
    assertEquals(await b.store.requestByTokenHash(await sha256Hex(t)), null);
  }
  const row = [...b.requests.values()][0];
  row.closedAt = new Date(now.getTime() - 31 * 24 * 3600_000);
  assertEquals((await ask(statusToken)).status, 404);
});

Deno.test("proof: type, size, magic bytes, single use", async () => {
  const b = backend();
  const { statusToken } = await (await placeOrder(b, goodOrder)).json();
  const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]);
  const send = (bytes: Uint8Array, type = "image/jpeg", token = statusToken) =>
    proof(
      new Request("https://f/public-proof", {
        method: "POST",
        body: bytes as unknown as BodyInit,
        headers: {
          "content-type": type,
          "x-status-token": token,
          origin: ORIGIN,
        },
      }),
      b.deps(),
    );
  assertEquals((await send(jpeg, "image/png")).status, 415);
  assertEquals((await send(new Uint8Array([1, 2, 3, 4]))).status, 415);
  assertEquals(
    (await send(new Uint8Array(2 * 1024 * 1024 + 1).fill(0xff))).status,
    413,
  );
  assertEquals((await send(jpeg, "image/jpeg", "x".repeat(22))).status, 404);
  assertEquals((await send(jpeg)).status, 201);
  assertEquals((await send(jpeg)).status, 404, "second use rejected");
});
