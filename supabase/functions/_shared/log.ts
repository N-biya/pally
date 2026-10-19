/**
 * Metadata-only logger (SEC §5 Logging). Only allow-listed fields are
 * written; anything else (message text, transcripts, audio, phones,
 * addresses, names) is dropped and counted, so a careless call can't leak
 * content.
 */
export const LOG_FIELDS = [
  "requestId",
  "businessId",
  "inputType",
  "model",
  "latencyMs",
  "status",
  "errorCode",
  "attempt",
] as const;

export type LogField = typeof LOG_FIELDS[number];
export type LogEntry = Partial<Record<LogField, string | number | boolean>>;

const allowed = new Set<string>(LOG_FIELDS);

/** Keeps allow-listed scalar fields; reports how many were refused. */
export function sanitizeLog(
  fields: Record<string, unknown>,
): LogEntry & { refused?: number } {
  const out: Record<string, string | number | boolean> = {};
  let refused = 0;
  for (const [k, v] of Object.entries(fields)) {
    if (
      allowed.has(k) &&
      (typeof v === "string" || typeof v === "number" ||
        typeof v === "boolean")
    ) {
      out[k] = v;
    } else {
      refused++;
    }
  }
  return refused ? { ...out, refused } : out;
}

export type Logger = (event: string, fields: Record<string, unknown>) => void;

export const log: Logger = (event, fields) =>
  console.log(JSON.stringify({ event, ...sanitizeLog(fields) }));
