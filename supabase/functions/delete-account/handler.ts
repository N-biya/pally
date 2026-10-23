import { fail, HttpError, json } from "../_shared/errors.ts";
import type { Logger } from "../_shared/log.ts";

/** Who the JWT belongs to, and when they last signed in. */
export type Account = { userId: string; lastSignInAt: Date | null };

/** Everything the handler touches, injected so tests run without network. */
export interface DeleteAccountDeps {
  /** The account for a valid JWT, else null. */
  accountFor(jwt: string): Promise<Account | null>;
  /** Businesses where the user is `owner` (service role). */
  ownedBusinesses(userId: string): Promise<string[]>;
  /** Removes every payment proof under `{businessId}/`. */
  purgeStorage(businessId: string): Promise<void>;
  /** Deletes the business row; every table cascades from it. */
  deleteBusiness(businessId: string): Promise<void>;
  /** Deletes the `auth.users` row (memberships cascade). */
  deleteUser(userId: string): Promise<void>;
  log: Logger;
  now?: () => Date;
}

/**
 * The seller must have signed in again just before deleting (SEC §9), so a
 * session left on a lost phone can't wipe the business.
 */
export const REAUTH_WINDOW_MS = 10 * 60 * 1000;

/**
 * `POST /delete-account` (SET-07, SEC §9). Order matters for idempotency:
 * storage, then the business (cascade), then the user last — a retry after
 * a partial failure finds less to do and finishes the job. Once the user is
 * gone the JWT no longer resolves, which the app treats as already deleted.
 */
export async function handle(
  req: Request,
  deps: DeleteAccountDeps,
): Promise<Response> {
  try {
    if (req.method !== "POST") throw new HttpError("invalid_input");
    const jwt = (req.headers.get("authorization") ?? "")
      .match(/^Bearer\s+(.+)$/i)?.[1];
    if (!jwt) throw new HttpError("unauthorized");
    const account = await deps.accountFor(jwt);
    if (!account) throw new HttpError("unauthorized");
    const now = deps.now?.() ?? new Date();
    const signedIn = account.lastSignInAt?.getTime() ?? 0;
    if (now.getTime() - signedIn > REAUTH_WINDOW_MS) {
      throw new HttpError("reauth_required");
    }

    const owned = await deps.ownedBusinesses(account.userId);
    for (const businessId of owned) {
      await deps.purgeStorage(businessId);
      await deps.deleteBusiness(businessId);
      deps.log("delete-account", { businessId, status: "business_deleted" });
    }
    await deps.deleteUser(account.userId);
    deps.log("delete-account", { status: "ok" });
    return json({ deleted: true });
  } catch (e) {
    const code = e instanceof HttpError ? e.code : "internal";
    deps.log("delete-account", { status: "error", errorCode: code });
    return fail(code);
  }
}
