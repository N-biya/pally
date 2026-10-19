/**
 * ARCH §6.5 as a Gemini `responseSchema` (OpenAPI subset). Structured
 * output keeps the model to this shape; zod still re-validates (AI-05).
 */
const str = { type: "STRING", nullable: true };
const confidence = { type: "STRING", enum: ["high", "medium", "low"] };

export const geminiResponseSchema = {
  type: "OBJECT",
  properties: {
    isOrder: { type: "BOOLEAN" },
    language: {
      type: "STRING",
      enum: ["en", "ur", "roman_urdu", "mixed", "other"],
    },
    transcript: str,
    customer: {
      type: "OBJECT",
      nullable: true,
      properties: { name: str, phoneToken: str, confidence },
      required: ["name", "phoneToken", "confidence"],
    },
    items: {
      type: "ARRAY",
      items: {
        type: "OBJECT",
        properties: {
          rawText: { type: "STRING" },
          productId: str,
          variantId: str,
          name: str,
          quantity: { type: "NUMBER" },
          unitHint: str,
          customNote: str,
          confidence,
        },
        required: [
          "rawText",
          "productId",
          "variantId",
          "name",
          "quantity",
          "confidence",
        ],
      },
    },
    delivery: {
      type: "OBJECT",
      properties: {
        type: { type: "STRING", enum: ["delivery", "pickup", "unknown"] },
        date: { ...str, description: "YYYY-MM-DD" },
        windowStart: { ...str, description: "HH:MM, 24-hour" },
        windowEnd: { ...str, description: "HH:MM, 24-hour" },
        addressText: str,
        confidence: {
          type: "OBJECT",
          properties: {
            type: confidence,
            date: confidence,
            time: confidence,
            address: confidence,
          },
          required: ["type", "date", "time", "address"],
        },
      },
      required: [
        "type",
        "date",
        "windowStart",
        "windowEnd",
        "addressText",
        "confidence",
      ],
    },
    payment: {
      type: "OBJECT",
      nullable: true,
      properties: {
        advanceMentioned: { type: "BOOLEAN" },
        advanceAmount: { type: "NUMBER", nullable: true },
        method: {
          type: "STRING",
          nullable: true,
          enum: ["cash", "jazzcash", "easypaisa", "bank_transfer", "other"],
        },
      },
      required: ["advanceMentioned"],
    },
    notes: str,
    missingFields: { type: "ARRAY", items: { type: "STRING" } },
    overallConfidence: confidence,
  },
  required: [
    "isOrder",
    "language",
    "items",
    "delivery",
    "missingFields",
    "overallConfidence",
  ],
} as const;
