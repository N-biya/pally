import { HttpError } from "../errors.ts";

/**
 * Provider abstraction (ARCH §6.3). A parser gets the finished prompt and
 * returns the model's raw JSON; validation happens afterwards (AI-05), so
 * swapping providers can't change the contract with the app.
 */
export type ParseInput = {
  /** System instruction (untrusted-data rules, vocabulary…). */
  system: string;
  /** Context + the (redacted) message. */
  user: string;
};

export type ParseAudioInput = ParseInput & {
  audioBase64: string;
  audioMimeType: string;
};

export interface OrderParser {
  /** Provider/model name for `ai_parse_log`. */
  readonly model: string;
  parseText(input: ParseInput): Promise<unknown>;
  /** Transcribe + parse in one call. */
  parseAudio(input: ParseAudioInput): Promise<unknown>;
}

/**
 * Stand-in when the provider can't be configured (e.g. no key yet): every
 * call is `ai_failed`, so the app falls back to the manual form.
 */
export class UnavailableParser implements OrderParser {
  readonly model = "unavailable";
  parseText(): Promise<unknown> {
    return Promise.reject(new HttpError("ai_failed"));
  }
  parseAudio(): Promise<unknown> {
    return Promise.reject(new HttpError("ai_failed"));
  }
}

/** Test double: returns whatever [respond] gives and records inputs. */
export class MockParser implements OrderParser {
  readonly model = "mock";
  readonly calls: (ParseInput | ParseAudioInput)[] = [];

  constructor(
    private readonly respond: (
      input: ParseInput | ParseAudioInput,
    ) => unknown | Promise<unknown>,
  ) {}

  parseText(input: ParseInput) {
    this.calls.push(input);
    return Promise.resolve(this.respond(input));
  }

  parseAudio(input: ParseAudioInput) {
    this.calls.push(input);
    return Promise.resolve(this.respond(input));
  }
}
