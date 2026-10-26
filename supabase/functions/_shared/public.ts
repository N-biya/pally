/**
 * Helpers for the public, no-JWT functions (SEC §11.3): CORS allow-list,
 * hashed rate-limit keys, Turnstile, tokens and phone normalisation.
 */

/** Origins allowed to call the public functions (comma-separated env). */
export function allowedOrigins(): string[] {
  return (Deno.env.get("ORDER_PAGE_ORIGINS") ??
    "https://pally-order.pages.dev")
    .split(",").map((o) => o.trim()).filter(Boolean);
}

/** CORS headers for [req]'s origin when it is on the allow-list. */
export function corsHeaders(
  req: Request,
  origins = allowedOrigins(),
): Record<string, string> {
  const origin = req.headers.get("origin");
  if (!origin || !origins.includes(origin)) return {};
  return {
    "access-control-allow-origin": origin,
    "access-control-allow-methods": "GET, POST, OPTIONS",
    "access-control-allow-headers": "content-type",
    "access-control-max-age": "600",
    vary: "Origin",
  };
}

export const publicJson = (
  body: unknown,
  status: number,
  headers: Record<string, string> = {},
) =>
  new Response(JSON.stringify(body), {
    status,
    headers: {
      "content-type": "application/json",
      "x-content-type-options": "nosniff",
      ...headers,
    },
  });

export type PublicError =
  | "invalid_input"
  | "payload_too_large"
  | "not_found"
  | "paused"
  | "slot_full"
  | "too_soon"
  | "too_far"
  | "closed"
  | "rate_limited"
  | "bot_check_failed"
  | "unavailable"
  | "unsupported_media"
  | "internal";

const STATUS: Record<PublicError, number> = {
  invalid_input: 400,
  payload_too_large: 413,
  not_found: 404,
  paused: 409,
  slot_full: 409,
  too_soon: 409,
  too_far: 409,
  closed: 409,
  rate_limited: 429,
  bot_check_failed: 403,
  unavailable: 503,
  unsupported_media: 415,
  internal: 500,
};

export const publicFail = (
  code: PublicError,
  headers: Record<string, string> = {},
) => publicJson({ code }, STATUS[code], headers);

export class PublicHttpError extends Error {
  constructor(readonly code: PublicError) {
    super(code);
  }
}

export async function sha256Hex(text: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(text),
  );
  return [...new Uint8Array(digest)]
    .map((b) => b.toString(16).padStart(2, "0")).join("");
}

/** Raw IPs are never stored: sha256(ip + secret salt + Karachi day). */
export async function ipKey(req: Request, now: Date): Promise<string> {
  const ip = req.headers.get("cf-connecting-ip") ??
    req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ?? "unknown";
  const day = new Date(now.getTime() + 5 * 3600_000).toISOString().slice(
    0,
    10,
  );
  const salt = Deno.env.get("RATE_LIMIT_SALT") ?? "pally";
  return `ip:${await sha256Hex(`${ip}|${salt}|${day}`)}`;
}

/** 128-bit random token, base64url (SEC §11.7). */
export function newStatusToken(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(16));
  return btoa(String.fromCharCode(...bytes))
    .replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
}

/** Pakistani mobile numbers to E.164 (`+923001234567`); null if not one. */
export function normalizePkPhone(raw: string): string | null {
  let d = raw.replace(/[\s\-()]/g, "");
  if (d.startsWith("+")) d = d.slice(1);
  if (d.startsWith("0092")) d = d.slice(2);
  if (d.startsWith("92")) d = d.slice(2);
  else if (d.startsWith("0")) d = d.slice(1);
  return /^3\d{9}$/.test(d) ? `+92${d}` : null;
}

/** Cloudflare Turnstile check (free). Fails closed unless explicitly
 * disabled for local development with TURNSTILE_DISABLED=true. */
export async function verifyTurnstile(
  token: string | undefined,
  fetcher: typeof fetch = fetch,
): Promise<boolean> {
  if (Deno.env.get("TURNSTILE_DISABLED") === "true") return true;
  const secret = Deno.env.get("TURNSTILE_SECRET");
  if (!secret || !token) return false;
  try {
    const res = await fetcher(
      "https://challenges.cloudflare.com/turnstile/v0/siteverify",
      {
        method: "POST",
        body: new URLSearchParams({ secret, response: token }),
      },
    );
    const out = await res.json() as { success?: boolean };
    return out.success === true;
  } catch {
    return false;
  }
}

/** Reads at most [max] bytes of body text. */
export async function readCapped(req: Request, max: number): Promise<string> {
  const declared = Number(req.headers.get("content-length") ?? "0");
  if (declared > max) throw new PublicHttpError("payload_too_large");
  const buf = new Uint8Array(await req.arrayBuffer());
  if (buf.byteLength > max) throw new PublicHttpError("payload_too_large");
  return new TextDecoder().decode(buf);
}
