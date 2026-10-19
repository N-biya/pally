/**
 * Scoring for the AI eval (AI-06, ARCH §6.8). Only fields present in a
 * case's `expect` are scored, so cases can focus on what they test.
 */

export type ExpectedItem = {
  productId: string | null;
  variantId: string | null;
  quantity: number;
};

export type Expect = {
  isOrder: boolean;
  items?: ExpectedItem[];
  delivery?: {
    type?: string;
    date?: string;
    windowStart?: string;
    windowEnd?: string;
    /** Case-insensitive substring of `addressText`. */
    address?: string;
  };
  payment?: { advanceMentioned?: boolean; method?: string };
  customer?: { phoneToken?: string };
};

export type EvalCase = {
  id: string;
  catalog: string;
  today: string;
  input:
    | { inputType: "text"; text: string; customerNameHint?: string }
    | { inputType: "audio"; audioFile: string; audioMimeType: string };
  script?: string;
  expect: Expect;
  tags: string[];
};

/** The parts of a (validated) result the scorer reads. */
export type Actual = {
  isOrder: boolean;
  items: {
    productId: string | null;
    variantId: string | null;
    quantity: number;
  }[];
  delivery: {
    type: string;
    date: string | null;
    windowStart: string | null;
    windowEnd: string | null;
    addressText: string | null;
  };
  payment: { advanceMentioned: boolean; method: string | null } | null;
  customer: { phoneToken: string | null } | null;
};

export type FieldResult = {
  field: string;
  ok: boolean;
  expected: unknown;
  actual: unknown;
};

/** Every scored field of one case. */
export function scoreCase(expect: Expect, actual: Actual): FieldResult[] {
  const out: FieldResult[] = [];
  const add = (field: string, expected: unknown, got: unknown, ok?: boolean) =>
    out.push({ field, expected, actual: got, ok: ok ?? expected === got });

  add("isOrder", expect.isOrder, actual.isOrder);
  if (!expect.isOrder) return out;

  if (expect.items) {
    add("items.count", expect.items.length, actual.items.length);
    // Greedy match: same product (and variant when possible) first.
    const pool = [...actual.items];
    for (const e of expect.items) {
      let i = pool.findIndex((a) =>
        a.productId === e.productId && a.variantId === e.variantId
      );
      if (i < 0) i = pool.findIndex((a) => a.productId === e.productId);
      const a = i >= 0 ? pool.splice(i, 1)[0] : undefined;
      add("items.product", e.productId, a?.productId ?? "(none)");
      add("items.variant", e.variantId, a ? a.variantId : "(none)");
      add("items.quantity", e.quantity, a?.quantity ?? "(none)");
    }
  }

  const d = expect.delivery;
  if (d) {
    if (d.type !== undefined) {
      add("delivery.type", d.type, actual.delivery.type);
    }
    if (d.date !== undefined) {
      add("delivery.date", d.date, actual.delivery.date);
    }
    if (d.windowStart !== undefined) {
      add("delivery.windowStart", d.windowStart, actual.delivery.windowStart);
    }
    if (d.windowEnd !== undefined) {
      add("delivery.windowEnd", d.windowEnd, actual.delivery.windowEnd);
    }
    if (d.address !== undefined) {
      const got = actual.delivery.addressText;
      add(
        "delivery.address",
        d.address,
        got,
        got !== null && got.toLowerCase().includes(d.address.toLowerCase()),
      );
    }
  }

  const p = expect.payment;
  if (p?.advanceMentioned !== undefined) {
    add(
      "payment.advanceMentioned",
      p.advanceMentioned,
      actual.payment?.advanceMentioned ?? false,
    );
  }
  if (p?.method !== undefined) {
    add("payment.method", p.method, actual.payment?.method ?? null);
  }
  if (expect.customer?.phoneToken !== undefined) {
    add(
      "customer.phoneToken",
      expect.customer.phoneToken,
      actual.customer?.phoneToken ?? null,
    );
  }
  return out;
}

export type CaseOutcome = {
  case: EvalCase;
  fields: FieldResult[];
  error?: string;
};

const pct = (n: number, d: number) =>
  d === 0 ? "—" : `${((100 * n) / d).toFixed(1)}%`;

/** Overall field accuracy (0–1) across scored cases. */
export function fieldAccuracy(outcomes: CaseOutcome[]): number {
  const all = outcomes.flatMap((o) => o.fields);
  return all.length ? all.filter((f) => f.ok).length / all.length : 0;
}

/** The Markdown report (ARCH §6.8). Shows ids and fields, never inputs. */
export function report(
  outcomes: CaseOutcome[],
  meta: {
    model: string;
    promptVersion: string;
    date: string;
    skipped: string[];
  },
): string {
  const scored = outcomes.filter((o) => !o.error);
  const fields = new Map<string, { ok: number; n: number }>();
  for (const f of scored.flatMap((o) => o.fields)) {
    const s = fields.get(f.field) ?? { ok: 0, n: 0 };
    s.n++;
    if (f.ok) s.ok++;
    fields.set(f.field, s);
  }
  const tags = new Map<string, { ok: number; n: number }>();
  for (const o of scored) {
    const perfect = o.fields.every((f) => f.ok);
    for (const t of o.case.tags) {
      const s = tags.get(t) ?? { ok: 0, n: 0 };
      s.n++;
      if (perfect) s.ok++;
      tags.set(t, s);
    }
  }
  // isOrder precision / recall (positive = "is an order").
  let tp = 0, fp = 0, fn = 0;
  for (const o of scored) {
    const f = o.fields.find((x) => x.field === "isOrder")!;
    if (f.actual === true && f.expected === true) tp++;
    if (f.actual === true && f.expected === false) fp++;
    if (f.actual === false && f.expected === true) fn++;
  }

  const lines = [
    `# AI eval report`,
    ``,
    `- Date: ${meta.date}`,
    `- Model: \`${meta.model}\` · prompt \`${meta.promptVersion}\``,
    `- Cases: ${scored.length} scored, ${
      outcomes.length - scored.length
    } errored, ${meta.skipped.length} skipped`,
    `- **Field accuracy: ${
      pct(
        scored.flatMap((o) => o.fields).filter((f) => f.ok).length,
        scored.flatMap((o) => o.fields).length,
      )
    }**`,
    `- isOrder precision ${pct(tp, tp + fp)}, recall ${pct(tp, tp + fn)}`,
    ``,
    `## Per field`,
    ``,
    `| Field | Correct | Accuracy |`,
    `|---|---|---|`,
    ...[...fields].sort().map(([k, s]) =>
      `| ${k} | ${s.ok}/${s.n} | ${pct(s.ok, s.n)} |`
    ),
    ``,
    `## Per tag (cases fully correct)`,
    ``,
    `| Tag | Cases | Fully correct |`,
    `|---|---|---|`,
    ...[...tags].sort().map(([k, s]) =>
      `| ${k} | ${s.n} | ${pct(s.ok, s.n)} |`
    ),
    ``,
    `## Misses`,
    ``,
  ];
  const misses = scored.flatMap((o) =>
    o.fields.filter((f) => !f.ok).map((f) =>
      `- \`${o.case.id}\` ${f.field}: expected \`${
        JSON.stringify(f.expected)
      }\`, got \`${JSON.stringify(f.actual)}\``
    )
  );
  lines.push(...(misses.length ? misses : ["None."]));
  const errors = outcomes.filter((o) => o.error);
  if (errors.length) {
    lines.push("", "## Errors", "");
    for (const o of errors) lines.push(`- \`${o.case.id}\`: ${o.error}`);
  }
  if (meta.skipped.length) {
    lines.push("", "## Skipped", "", ...meta.skipped.map((s) => `- ${s}`));
  }
  return lines.join("\n") + "\n";
}
