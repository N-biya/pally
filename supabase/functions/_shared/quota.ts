import { HttpError } from "./errors.ts";

/** Counts one AI call and reports the day's total and the limit. */
export interface QuotaStore {
  use(
    businessId: string,
    day: string,
  ): Promise<{ used: number; quota: number }>;
}

/** The Asia/Karachi calendar day (UTC+5, no DST) as `YYYY-MM-DD`. */
export const karachiDate = (now: Date): string =>
  new Date(now.getTime() + 5 * 3600_000).toISOString().slice(0, 10);

/**
 * AI-02: bump the counter, then refuse with `429 quota_exceeded` when the
 * business is over `ai_daily_quota` for its Karachi day.
 */
export async function enforceQuota(
  store: QuotaStore,
  businessId: string,
  now = new Date(),
): Promise<{ used: number; quota: number }> {
  const usage = await store.use(businessId, karachiDate(now));
  if (usage.used > usage.quota) throw new HttpError("quota_exceeded");
  return usage;
}
