import { HttpError } from "../errors.ts";
import type { OrderParser, ParseAudioInput, ParseInput } from "./provider.ts";

/** Longest wait the app is told to hold off for. */
export const MAX_RETRY_AFTER_S = 3600;
/** How long a missing model / rejected key is skipped. */
const UNAVAILABLE_S = 3600;

type Rest = { until: number; busy: boolean };

/**
 * Tries free-tier parsers in order (ARCH §6.3): a busy one (quota spent)
 * is skipped for its `retryAfter`, an unavailable one for an hour, so a
 * spent quota costs one round trip per isolate, not one per request. Any
 * other failure is final — the next parser would not fix a bad message.
 * When every parser is resting: `ai_busy` with the shortest wait.
 */
export class FallbackParser implements OrderParser {
  private readonly rest = new Map<number, Rest>();
  private last: string;

  constructor(
    private readonly parsers: OrderParser[],
    private readonly now: () => number = Date.now,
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
    for (const [i, p] of this.parsers.entries()) {
      if ((this.rest.get(i)?.until ?? 0) > this.now()) continue;
      this.last = p.model;
      try {
        return await call(p);
      } catch (e) {
        if (!(e instanceof HttpError)) throw e;
        if (e.code === "ai_busy") {
          const s = Number(e.extra.retryAfter) || 30;
          this.rest.set(i, { until: this.now() + s * 1000, busy: true });
        } else if (e.extra.unavailable) {
          this.rest.set(i, {
            until: this.now() + UNAVAILABLE_S * 1000,
            busy: false,
          });
        } else {
          throw new HttpError(e.code);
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
