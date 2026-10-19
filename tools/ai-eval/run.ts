/**
 * AI eval runner (AI-06, ARCH §6.8). Runs every case through the same
 * prompt, provider and validation as `parse-order`, in process, with the
 * fixture catalogs; writes a Markdown report.
 *
 *   # live (needs GEMINI_API_KEY, optional AI_MODEL)
 *   deno run --allow-read --allow-write --allow-env --allow-net \
 *     tools/ai-eval/run.ts --out tools/ai-eval/reports/baseline.md
 *
 *   # oracle: answers with each case's expectation (tests the scorer)
 *   deno run --allow-read --allow-write tools/ai-eval/run.ts --mock
 */
import { parseArgs } from "jsr:@std/cli@1/parse-args";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";
import { dirname, fromFileUrl, join } from "jsr:@std/path@1";
import { parserFromEnv } from "../../supabase/functions/_shared/ai/factory.ts";
import {
  buildUserPrompt,
  type CompactProduct,
  PROMPT_VERSION,
  SYSTEM_INSTRUCTION,
} from "../../supabase/functions/_shared/ai/prompt.ts";
import {
  MockParser,
  type OrderParser,
} from "../../supabase/functions/_shared/ai/provider.ts";
import { sanitizeResult } from "../../supabase/functions/_shared/ai/validate.ts";
import { oracleResult } from "./oracle.ts";
import {
  type CaseOutcome,
  type EvalCase,
  fieldAccuracy,
  report,
  scoreCase,
} from "./score.ts";

const here = dirname(fromFileUrl(import.meta.url));
const args = parseArgs(Deno.args, {
  boolean: ["mock"],
  string: ["out", "only", "delay"],
});

const cases: EvalCase[] = (await Deno.readTextFile(join(here, "cases.jsonl")))
  .split("\n")
  .filter((l) => l.trim())
  .map((l) => JSON.parse(l))
  .filter((c: EvalCase) => !args.only || c.id.startsWith(args.only));

const catalogs = new Map<
  string,
  { businessType: string; products: CompactProduct[] }
>();
for (const name of new Set(cases.map((c) => c.catalog))) {
  catalogs.set(
    name,
    JSON.parse(await Deno.readTextFile(join(here, "catalogs", `${name}.json`))),
  );
}

let current: EvalCase | undefined;
const parser: OrderParser = args.mock
  ? new MockParser(() => oracleResult(current!))
  : parserFromEnv(Deno.env);
// Free tier is ~10 requests/minute.
const delayMs = Number(args.delay ?? (args.mock ? 0 : 6500));

const outcomes: CaseOutcome[] = [];
const skipped: string[] = [];
for (const c of cases) {
  current = c;
  const catalog = catalogs.get(c.catalog)!;
  const user = buildUserPrompt({
    today: c.today,
    businessType: catalog.businessType,
    catalog: catalog.products,
    customerNameHint: c.input.inputType === "text"
      ? c.input.customerNameHint
      : undefined,
    inputType: c.input.inputType,
    message: c.input.inputType === "text" ? c.input.text : undefined,
  });
  const prompt = { system: SYSTEM_INSTRUCTION, user };
  try {
    let raw: unknown;
    if (c.input.inputType === "audio") {
      let bytes: Uint8Array;
      try {
        bytes = await Deno.readFile(join(here, c.input.audioFile));
      } catch {
        skipped.push(`\`${c.id}\`: record ${c.input.audioFile} (see README)`);
        continue;
      }
      raw = await parser.parseAudio({
        ...prompt,
        audioBase64: encodeBase64(bytes),
        audioMimeType: c.input.audioMimeType,
      });
    } else {
      raw = await parser.parseText(prompt);
    }
    const result = sanitizeResult(raw, catalog.products, c.today);
    outcomes.push({ case: c, fields: scoreCase(c.expect, result) });
  } catch (e) {
    outcomes.push({
      case: c,
      fields: [],
      error: e instanceof Error ? e.message : String(e),
    });
  }
  console.log(`${c.id} done`);
  if (delayMs) await new Promise((r) => setTimeout(r, delayMs));
}

const md = report(outcomes, {
  model: parser.model,
  promptVersion: PROMPT_VERSION,
  date: new Date().toISOString().slice(0, 10),
  skipped,
});
if (args.out) {
  await Deno.mkdir(dirname(args.out), { recursive: true });
  await Deno.writeTextFile(args.out, md);
  console.log(`Wrote ${args.out}`);
} else {
  console.log(md);
}
console.log(`Field accuracy: ${(100 * fieldAccuracy(outcomes)).toFixed(1)}%`);
