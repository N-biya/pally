import { z } from "npm:zod@3.23.8";
import { MAX_TEXT_CHARS } from "./limits.ts";

const isoDate = z.string().regex(/^\d{4}-\d{2}-\d{2}$/);

/** `POST /parse-order` body (ARCH §6.3). Unknown keys are rejected. */
export const ParseRequest = z.discriminatedUnion("inputType", [
  z.object({
    draftId: z.string().uuid(),
    inputType: z.literal("text"),
    text: z.string().trim().min(1).max(MAX_TEXT_CHARS),
    customerNameHint: z.string().max(100).optional(),
    clientToday: isoDate.optional(),
  }).strict(),
  z.object({
    draftId: z.string().uuid(),
    inputType: z.literal("audio"),
    audioBase64: z.string().min(1).regex(/^[A-Za-z0-9+/]+={0,2}$/),
    audioMimeType: z.string().min(1).max(60),
    customerNameHint: z.string().max(100).optional(),
    clientToday: isoDate.optional(),
  }).strict(),
]);
export type ParseRequest = z.infer<typeof ParseRequest>;

const confidence = z.enum(["high", "medium", "low"]);
const hhmm = z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/);

/**
 * The contract with the app (ARCH §6.5). `.strip()` (zod's default) drops
 * unknown fields the model adds (SEC §6).
 */
export const ParseResult = z.object({
  isOrder: z.boolean(),
  language: z.enum(["en", "ur", "roman_urdu", "mixed", "other"]).catch(
    "other",
  ),
  transcript: z.string().max(20000).nullable().catch(null),
  customer: z.object({
    name: z.string().max(100).nullable().catch(null),
    phoneToken: z.string().regex(/^\[\[PHONE_\d+\]\]$/).nullable().catch(null),
    confidence: confidence.catch("low"),
  }).nullable().catch(null),
  items: z.array(z.object({
    rawText: z.string().max(500),
    productId: z.string().nullable().catch(null),
    variantId: z.string().nullable().catch(null),
    name: z.string().max(200).nullable().catch(null),
    quantity: z.number(),
    unitHint: z.string().max(30).nullable().catch(null),
    customNote: z.string().max(500).nullable().catch(null),
    confidence: confidence.catch("low"),
  })).max(100),
  delivery: z.object({
    type: z.enum(["delivery", "pickup", "unknown"]).catch("unknown"),
    date: isoDate.nullable().catch(null),
    windowStart: hhmm.nullable().catch(null),
    windowEnd: hhmm.nullable().catch(null),
    addressText: z.string().max(500).nullable().catch(null),
    confidence: z.object({
      type: confidence.catch("low"),
      date: confidence.catch("low"),
      time: confidence.catch("low"),
      address: confidence.catch("low"),
    }).catch({ type: "low", date: "low", time: "low", address: "low" }),
  }),
  payment: z.object({
    advanceMentioned: z.boolean().catch(false),
    advanceAmount: z.number().nonnegative().nullable().catch(null),
    method: z.enum(["cash", "jazzcash", "easypaisa", "bank_transfer", "other"])
      .nullable().catch(null),
  }).nullable().catch(null),
  notes: z.string().max(1000).nullable().catch(null),
  missingFields: z.array(z.string().max(60)).max(30).catch([]),
  overallConfidence: confidence.catch("low"),
});
export type ParseResult = z.infer<typeof ParseResult>;
