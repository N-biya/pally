import type { Caller } from "../_shared/auth.ts";
import { HttpError } from "../_shared/errors.ts";
import { enforceQuota, type QuotaStore } from "../_shared/quota.ts";
import type { ParseRequest } from "../_shared/schemas.ts";

/** The server steps after validation (ARCH §6.3 steps 3–7). */
export interface PipelineDeps {
  quota: QuotaStore;
  now?: () => Date;
}

/** Builds `ParseOrderDeps.parse`: quota first, so failures still count. */
export const makeParse =
  (deps: PipelineDeps) =>
  async (caller: Caller, _input: ParseRequest): Promise<unknown> => {
    await enforceQuota(deps.quota, caller.businessId, deps.now?.());
    // AI-03…05: catalog, provider call, validation.
    throw new HttpError("ai_failed");
  };
