import { HttpError } from "./errors.ts";

/** Who is calling: from the JWT, never from the request body (SEC §5). */
export type Caller = { userId: string; businessId: string };

/** Lookups behind [resolveCaller]; real ones use a user-scoped client. */
export interface AuthLookups {
  /** The user id for a valid JWT, else null. */
  userFor(jwt: string): Promise<string | null>;

  /** The user's business via `business_members` (RLS applies), or null. */
  businessFor(jwt: string, userId: string): Promise<string | null>;
}

export async function resolveCaller(
  req: Request,
  lookups: AuthLookups,
): Promise<Caller> {
  const header = req.headers.get("authorization") ?? "";
  const jwt = header.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!jwt) throw new HttpError("unauthorized");
  const userId = await lookups.userFor(jwt);
  if (!userId) throw new HttpError("unauthorized");
  const businessId = await lookups.businessFor(jwt, userId);
  if (!businessId) throw new HttpError("no_business");
  return { userId, businessId };
}
