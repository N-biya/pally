import { HttpError } from "../errors.ts";

const DEFAULT_RETRY_AFTER_S = 30;

type Fetch = typeof fetch;

/**
 * One provider call with the shared policy (ARCH §6.3): timeout, one retry
 * on 5xx or timeout; 429 → `ai_busy` with `retryAfter`; a missing model or
 * rejected key → `ai_failed` marked `unavailable` so a fallback chain can
 * move on. Nothing from provider error bodies reaches the client.
 */
export async function providerFetch(
  fetchFn: Fetch,
  url: string,
  init: () => RequestInit,
  timeoutMs: number,
): Promise<Response> {
  for (let attempt = 1;; attempt++) {
    let res: Response;
    try {
      res = await fetchFn(url, {
        ...init(),
        signal: AbortSignal.timeout(timeoutMs),
      });
    } catch {
      // Timeout or network: one retry, then give up.
      if (attempt < 2) continue;
      throw new HttpError("ai_failed");
    }
    if (res.status === 429) {
      throw new HttpError("ai_busy", {
        retryAfter: await retryAfterOf(res),
      });
    }
    if (res.status >= 500 && attempt < 2) {
      await res.body?.cancel();
      continue;
    }
    if ([401, 403, 404].includes(res.status)) {
      await res.body?.cancel();
      throw new HttpError("ai_failed", { unavailable: 1 });
    }
    if (!res.ok) {
      await res.body?.cancel();
      throw new HttpError("ai_failed");
    }
    return res;
  }
}

/**
 * Seconds to wait: the `retry-after` header, else Google's `retryDelay`
 * ("62470s") from the body, else a default. Only the number is read.
 */
async function retryAfterOf(res: Response): Promise<number> {
  const header = Number(res.headers.get("retry-after"));
  if (header > 0) return Math.ceil(header);
  const body = await res.text().catch(() => "");
  const delay = /"retryDelay":\s*"(\d+(?:\.\d+)?)s"/.exec(body);
  return delay ? Math.ceil(Number(delay[1])) : DEFAULT_RETRY_AFTER_S;
}

/** Parses [text] as JSON; anything else is ai_failed. */
export function parseJsonText(text: string | undefined | null): unknown {
  if (!text) throw new HttpError("ai_failed");
  try {
    return JSON.parse(text);
  } catch {
    throw new HttpError("ai_failed");
  }
}
