# AI evaluation harness (AI-06)

Scores the `parse-order` prompt + model on a fixed set of synthetic WhatsApp
orders, so prompt or model changes are measured, not guessed (ARCH §6.8). It
runs the **same** prompt, provider and validation code as the edge function, in
process, against the fixture catalogs in `catalogs/` — no database or deployed
function needed.

## Files

- `cases.jsonl` — 62 cases: one JSON object per line with `input`, the
  `expect`ed fields, and `tags`. Only fields listed in `expect` are scored.
  `today` is Monday 2026-10-19 for every case. All names, addresses and numbers
  are invented.
- `catalogs/{bakery,food,clothing}.json` — fixture catalogs in the compact form
  the function sends to the model.
- `score.ts` — per-field scoring and the Markdown report; `oracle.ts` — a
  perfect fake model for `--mock`.
- `reports/` — committed reports. `baseline.md` is the first live run.

Coverage: audio 5, complaint 2, correction 1, custom_note 3, dozen 3, en 9,
exfiltration 2, fence_break 1, fractional 1, injection 10, json_smuggling 1,
missing_info 2, missing_time 1, mixed 4, multi_item 19, not_order 10, payment 3,
phone 1, pickup 7, price_question 1, relative_date 6, roman_urdu 36, today 4,
unknown_variant 1, urdu 5, vague_time 4, variant 4, variant_vs_quantity 6,
weekday 10, window 1.

## Run

```bash
# Harness self-check (no key): every case must score 100%
deno run --allow-read --allow-write tools/ai-eval/run.ts --mock

# Live, with your own Gemini key in the shell (never commit it)
GEMINI_API_KEY=... deno run --allow-read --allow-write --allow-env --allow-net \n  tools/ai-eval/run.ts --out tools/ai-eval/reports/baseline.md
```

Options: `--only b0` (ids starting with `b0`), `--delay 6500` (ms between calls;
the free tier allows about 10 a minute), `AI_MODEL=...` to try one model (the default runs the whole fallback chain;
set only `GROQ_API_KEY` to test Groq alone).

Target: ≥ 85% field accuracy now (AI-06), ≥ 90% before beta (ARCH §6.8). Run
before changing the prompt (`PROMPT_VERSION` in
`supabase/functions/_shared/ai/prompt.ts`) or the model.

## Audio cases

Voice notes can't be synthesised here, so the 5 audio cases are skipped until
recorded. Record each script as a WhatsApp-style voice note (Opus `.ogg`, under
3 minutes) and save it as the named file:

| File            | Say                                                                                         |
| --------------- | ------------------------------------------------------------------------------------------- |
| `audio/a01.ogg` | Assalam o alaikum, mujhe kal shaam ko do pound ka chocolate cake chahiye, DHA phase 5 mein. |
| `audio/a02.ogg` | Saturday ko 12 cupcakes aur ek red velvet cake ek pound ka, main khud le jaungi.            |
| `audio/a03.ogg` | Bhai parson dopehar ek baje teen kilo biryani bhej dena, Wapda Town.                        |
| `audio/a04.ogg` | Kya aaj haleem bana hua hai?                                                                |
| `audio/a05.ogg` | Medium size ki do kurtiyan aur ek dupatta, Friday tak courier kar dein.                     |
