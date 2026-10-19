/** One `ai_parse_log` row: metadata only, never content (SEC §5). */
export type ParseLogEntry = {
  businessId: string;
  inputType: "text" | "audio";
  model: string;
  latencyMs: number;
  status: "ok" | "error";
  errorCode?: string;
};

export interface ParseLogStore {
  record(entry: ParseLogEntry): Promise<void>;
}
