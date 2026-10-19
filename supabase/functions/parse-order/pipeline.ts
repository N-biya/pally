import type { OrderParser } from "../_shared/ai/provider.ts";
import {
  buildUserPrompt,
  SYSTEM_INSTRUCTION,
} from "../_shared/ai/prompt.ts";
import { sanitizeResult } from "../_shared/ai/validate.ts";
import type { Caller } from "../_shared/auth.ts";
import type { CatalogStore } from "../_shared/catalog.ts";
import { HttpError } from "../_shared/errors.ts";
import {
  enforceQuota,
  karachiDate,
  type QuotaStore,
} from "../_shared/quota.ts";
import type { ParseLogStore } from "../_shared/parse_log.ts";
import type { ParseRequest, ParseResult } from "../_shared/schemas.ts";

export type { ParseLogEntry, ParseLogStore } from "../_shared/parse_log.ts";

/** The server steps after validation (ARCH §6.3 steps 3–7). */
export interface PipelineDeps {
  quota: QuotaStore;
  catalog: CatalogStore;
  parser: OrderParser;
  parseLog: ParseLogStore;
  now?: () => Date;
}

/**
 * Builds `ParseOrderDeps.parse`: quota first (so failed calls still
 * count), then the catalog from the server — never from the request —
 * and today's Karachi date, then the provider, then validation. Every
 * provider attempt is logged to `ai_parse_log`.
 */
export const makeParse =
  (deps: PipelineDeps) =>
  async (caller: Caller, input: ParseRequest): Promise<ParseResult> => {
    const now = deps.now?.() ?? new Date();
    await enforceQuota(deps.quota, caller.businessId, now);
    const today = karachiDate(now);
    const { businessType, products } = await deps.catalog.load(
      caller.businessId,
    );
    const prompt = {
      system: SYSTEM_INSTRUCTION,
      user: buildUserPrompt({
        today,
        businessType,
        catalog: products,
        customerNameHint: input.customerNameHint,
        inputType: input.inputType,
        message: input.inputType === "text" ? input.text : undefined,
      }),
    };

    const started = Date.now();
    let errorCode: string | undefined;
    try {
      const raw = input.inputType === "text"
        ? await deps.parser.parseText(prompt)
        : await deps.parser.parseAudio({
          ...prompt,
          audioBase64: input.audioBase64,
          audioMimeType: input.audioMimeType,
        });
      return sanitizeResult(raw, products, today);
    } catch (e) {
      errorCode = e instanceof HttpError ? e.code : "internal";
      throw e;
    } finally {
      // Logging must never fail the request.
      await deps.parseLog.record({
        businessId: caller.businessId,
        inputType: input.inputType,
        model: deps.parser.model,
        latencyMs: Date.now() - started,
        status: errorCode ? "error" : "ok",
        errorCode,
      }).catch(() => {});
    }
  };
