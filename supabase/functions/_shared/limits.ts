import { HttpError } from "./errors.ts";

/** SEC §5 input limits. */
export const MAX_BODY_BYTES = 7 * 1024 * 1024;
export const MAX_TEXT_CHARS = 4000;
export const MAX_AUDIO_BYTES = 5 * 1024 * 1024;
export const MAX_AUDIO_SECONDS = 180;

/**
 * Allowed audio types with a conservative bitrate (bytes/second) used to
 * estimate duration from size: voice notes are low-bitrate Opus; other
 * formats assume typical phone-recorder rates.
 */
export const AUDIO_BYTES_PER_SECOND: Record<string, number> = {
  "audio/ogg": 4000, // ~32 kbps Opus (WhatsApp voice notes ≈ 16 kbps)
  "audio/opus": 4000,
  "audio/mpeg": 16000, // 128 kbps
  "audio/mp4": 16000,
  "audio/aac": 16000,
  "audio/wav": 32000, // 16 kHz mono PCM
};

/** Reads the body as text, refusing anything over [MAX_BODY_BYTES]. */
export async function readLimitedBody(req: Request): Promise<string> {
  const declared = Number(req.headers.get("content-length") ?? "0");
  if (declared > MAX_BODY_BYTES) throw new HttpError("payload_too_large");
  const buf = new Uint8Array(await req.arrayBuffer());
  if (buf.byteLength > MAX_BODY_BYTES) throw new HttpError("payload_too_large");
  return new TextDecoder().decode(buf);
}

/** Decoded size of a base64 string without decoding it. */
export function base64Bytes(b64: string): number {
  const pad = b64.endsWith("==") ? 2 : b64.endsWith("=") ? 1 : 0;
  return Math.floor((b64.length * 3) / 4) - pad;
}

/** Throws 415 for a disallowed MIME, 413 for too big / too long. */
export function checkAudio(mime: string, b64: string): void {
  const rate = AUDIO_BYTES_PER_SECOND[mime.toLowerCase().split(";")[0].trim()];
  if (!rate) throw new HttpError("unsupported_media");
  const bytes = base64Bytes(b64);
  if (bytes > MAX_AUDIO_BYTES || bytes / rate > MAX_AUDIO_SECONDS) {
    throw new HttpError("payload_too_large");
  }
}
