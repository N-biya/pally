import {
  type AuthLookups,
  type Caller,
  resolveCaller,
} from "../_shared/auth.ts";
import { fail, HttpError, json } from "../_shared/errors.ts";
import { checkAudio, readLimitedBody } from "../_shared/limits.ts";
import type { Logger } from "../_shared/log.ts";
import { ParseRequest } from "../_shared/schemas.ts";

/** Everything the handler needs, injected so tests run without network. */
export interface ParseOrderDeps {
  auth: AuthLookups;
  /** Quota, catalog, AI call and validation (AI-02…05). */
  parse(caller: Caller, input: ParseRequest): Promise<unknown>;
  log: Logger;
  requestId?: () => string;
}

/**
 * `POST /parse-order` (ARCH §6.3): auth → size guard → schema → audio
 * limits → parse. Errors become stable codes; content is never logged.
 */
export async function handle(
  req: Request,
  deps: ParseOrderDeps,
): Promise<Response> {
  const requestId = deps.requestId?.() ?? crypto.randomUUID();
  const started = Date.now();
  let businessId: string | undefined;
  let inputType: string | undefined;
  try {
    if (req.method !== "POST") throw new HttpError("invalid_input");
    const caller = await resolveCaller(req, deps.auth);
    businessId = caller.businessId;
    const body = await readLimitedBody(req);
    let raw: unknown;
    try {
      raw = JSON.parse(body);
    } catch {
      throw new HttpError("invalid_input");
    }
    const parsed = ParseRequest.safeParse(raw);
    if (!parsed.success) throw new HttpError("invalid_input");
    const input = parsed.data;
    inputType = input.inputType;
    if (input.inputType === "audio") {
      checkAudio(input.audioMimeType, input.audioBase64);
    }
    const result = await deps.parse(caller, input);
    deps.log("parse-order", {
      requestId,
      businessId,
      inputType,
      status: "ok",
      latencyMs: Date.now() - started,
    });
    return json(result);
  } catch (e) {
    const code = e instanceof HttpError ? e.code : "internal";
    deps.log("parse-order", {
      requestId,
      businessId,
      inputType,
      status: "error",
      errorCode: code,
      latencyMs: Date.now() - started,
    });
    return fail(code, e instanceof HttpError ? e.extra : {});
  }
}
