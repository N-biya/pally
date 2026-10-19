import type { OrderParser } from "../_shared/ai/provider.ts";
import {
  buildUserPrompt,
  SYSTEM_INSTRUCTION,
} from "../_shared/ai/prompt.ts";
import type { Caller } from "../_shared/auth.ts";
import type { CatalogStore } from "../_shared/catalog.ts";
import {
  enforceQuota,
  karachiDate,
  type QuotaStore,
} from "../_shared/quota.ts";
import type { ParseRequest } from "../_shared/schemas.ts";

/** The server steps after validation (ARCH §6.3 steps 3–7). */
export interface PipelineDeps {
  quota: QuotaStore;
  catalog: CatalogStore;
  parser: OrderParser;
  now?: () => Date;
}

/**
 * Builds `ParseOrderDeps.parse`: quota first (so failed calls still
 * count), then the catalog from the server — never from the request —
 * and today's Karachi date, then the provider.
 */
export const makeParse =
  (deps: PipelineDeps) =>
  async (caller: Caller, input: ParseRequest): Promise<unknown> => {
    const now = deps.now?.() ?? new Date();
    await enforceQuota(deps.quota, caller.businessId, now);
    const { businessType, products } = await deps.catalog.load(
      caller.businessId,
    );
    const user = buildUserPrompt({
      today: karachiDate(now),
      businessType,
      catalog: products,
      customerNameHint: input.customerNameHint,
      inputType: input.inputType,
      message: input.inputType === "text" ? input.text : undefined,
    });
    const prompt = { system: SYSTEM_INSTRUCTION, user };
    return input.inputType === "text"
      ? await deps.parser.parseText(prompt)
      : await deps.parser.parseAudio({
        ...prompt,
        audioBase64: input.audioBase64,
        audioMimeType: input.audioMimeType,
      });
  };
