import { HttpError } from "../errors.ts";
import type { OrderParser, ParseAudioInput, ParseInput } from "./provider.ts";

/** Longest wait the app is told to hold off for. */
export const MAX_RETRY_AFTER_S = 3600;
/**
 * No new provider is tried after this long, so the answer (worst case
 * this + one provider timeout) lands inside the app's 40 s wait.
 */
export const CHAIN_BUDGET_MS = 20_000;

type Rest = { until: number; busy: boolean };

/**
 * Tries free-tier parsers in order (ARCH §6.3) and moves on after any
 * provider failure. A busy one (quota spent) rests for its `retryAfter`,
 * an overloaded / missing one for its `restFor`, so a spent quota costs
 * one round trip per isolate, not one per request. When nothing answers:
 * `ai_busy` with the shortest wait if any parser is only busy, else
 * `ai_failed`.
 */
export class FallbackParser implements OrderParser {
  private readonly rest = new Map<number, Rest>();
  private last: string;

  constructor(
    private readonly parsers: OrderParser[],
    private readonly now: () => number = Date.now,
    private readonly budgetMs = CHAIN_BUDGET_MS,
  ) {
    if (parsers.length === 0) throw new Error("no parsers");
    this.last = parsers[0].model;
  }

  /** The parser that served (or failed) the latest call, for the log. */
  get model() {
    return this.last;
  }

  parseText(input: ParseInput) {
    return this.run((p) => p.parseText(input));
  }

  parseAudio(input: ParseAudioInput) {
    return this.run((p) => p.parseAudio(input));
  }

  private async run(call: (p: OrderParser) => Promise<unknown>) {
    const started = this.now();
    for (const [i, p] of this.parsers.entries()) {
      if ((this.rest.get(i)?.until ?? 0) > this.now()) continue;
      if (this.now() - started > this.budgetMs) break;
      this.last = p.model;
      try {
        return await call(p);
      } catch (e) {
        if (!(e instanceof HttpError)) throw e;
        if (e.code === "ai_busy") {
          const s = Number(e.extra.retryAfter) || 30;
          this.rest.set(i, { until: this.now() + s * 1000, busy: true });
        } else if (Number(e.extra.restFor) > 0) {
          this.rest.set(i, {
            until: this.now() + Number(e.extra.restFor) * 1000,
            busy: false,
          });
        }
      }
    }
    const waits = [...this.rest.values()]
      .filter((r) => r.busy && r.until > this.now())
      .map((r) => Math.ceil((r.until - this.now()) / 1000));
    if (waits.length === 0) throw new HttpError("ai_failed");
    throw new HttpError("ai_busy", {
      retryAfter: Math.min(...waits, MAX_RETRY_AFTER_S),
    });
  }
}
