import { HttpError } from "../errors.ts";

const DEFAULT_RETRY_AFTER_S = 30;

type Fetch = typeof fetch;

/** Rest after an overloaded (5xx) or timed-out provider. */
export const FLAKY_REST_S = 60;
/** Rest after a missing model or rejected key. */
export const GONE_REST_S = 3600;

/**
 * One provider call with the shared policy (ARCH §6.3). No retry here:
 * the fallback chain's next model is the retry. 429 → `ai_busy` with
 * `retryAfter`; 5xx / timeout → `ai_failed` with `restFor` 60 s; a missing
 * model or rejected key → `restFor` 1 h; any other failure → `ai_failed`.
 * Nothing from provider error bodies reaches the client.
 */
export async function providerFetch(
  fetchFn: Fetch,
  url: string,
  init: () => RequestInit,
  timeoutMs: number,
): Promise<Response> {
  let res: Response;
  try {
    res = await fetchFn(url, {
      ...init(),
      signal: AbortSignal.timeout(timeoutMs),
    });
  } catch {
    throw new HttpError("ai_failed", { restFor: FLAKY_REST_S });
  }
  if (res.status === 429) {
    throw new HttpError("ai_busy", { retryAfter: await retryAfterOf(res) });
  }
  if (res.ok) return res;
  await res.body?.cancel();
  if (res.status >= 500) {
    throw new HttpError("ai_failed", { restFor: FLAKY_REST_S });
  }
  if ([401, 403, 404].includes(res.status)) {
    throw new HttpError("ai_failed", { restFor: GONE_REST_S });
  }
  throw new HttpError("ai_failed");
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
