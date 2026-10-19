/** Pings the database so the free-tier project never pauses (BE-07). */
export type Ping = () => PromiseLike<{ error: unknown }>;

const json = (body: unknown, status: number) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });

/**
 * GET → `{ ok: true }` after a successful `select 1`. Anything else is 405.
 * Errors are reported without details (never leak DB messages).
 */
export async function handle(req: Request, ping: Ping): Promise<Response> {
  if (req.method !== "GET") return json({ ok: false }, 405);
  const { error } = await ping();
  return error ? json({ ok: false }, 503) : json({ ok: true }, 200);
}
