/**
 * Stable error codes (SEC §5). Clients branch on `code`; no stack traces or
 * provider text ever reach them.
 */
export type ErrorCode =
  | "unauthorized"
  | "reauth_required"
  | "no_business"
  | "invalid_input"
  | "payload_too_large"
  | "unsupported_media"
  | "quota_exceeded"
  | "ai_busy"
  | "ai_failed"
  | "internal";

const STATUS: Record<ErrorCode, number> = {
  unauthorized: 401,
  reauth_required: 403,
  no_business: 403,
  invalid_input: 400,
  payload_too_large: 413,
  unsupported_media: 415,
  quota_exceeded: 429,
  ai_busy: 503,
  ai_failed: 502,
  internal: 500,
};

export const json = (body: unknown, status = 200, headers?: HeadersInit) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", ...headers },
  });

/** `{ code, ...extra }` with the code's HTTP status. */
export function fail(
  code: ErrorCode,
  extra: Record<string, string | number> = {},
): Response {
  const headers: HeadersInit = typeof extra.retryAfter === "number"
    ? { "retry-after": String(extra.retryAfter) }
    : {};
  return json({ code, ...extra }, STATUS[code], headers);
}

/** Thrown inside handlers; turned into [fail] at the edge. */
export class HttpError extends Error {
  constructor(
    readonly code: ErrorCode,
    readonly extra: Record<string, string | number> = {},
  ) {
    super(code);
  }
}

export const statusOf = (code: ErrorCode) => STATUS[code];
