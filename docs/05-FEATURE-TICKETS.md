# Parchi — Feature Ticket List

Build tickets **in order** within each phase. Each ticket should be one focused commit/PR. Before starting a ticket, read the referenced sections. A ticket is done only when its acceptance criteria pass and tests are green.

**Legend**
- **Size:** S (≤ 2 h), M (½–1 day), L (1–2 days). Split anything bigger.
- **Refs:** `PRD` = 01-PRD.md requirement IDs, `ARCH §` = 02-TECHNICAL-ARCHITECTURE.md, `SEC §` = 03-SECURITY-AND-ACCESS.md, `FE §` = 04-FRONTEND-SPEC.md.
- **Dep:** tickets that must be done first.

## Phase overview
| Phase | Epics | Outcome |
|---|---|---|
| **1. Foundation** | SETUP, DS, DB, BE, AUTH, ONB | Signed-in seller with a themed, bilingual, empty app and a secure backend |
| **2. Core loop (Alpha)** | CAT, CUS, ORD, AI, CAP | Share a WhatsApp message → reviewed order saved, works offline |
| **3. Run the day (Beta)** | SYNC, PAY, PRP, DLV, MSG, REM | Payments, prep/delivery lists, messages, reminders, cloud sync |
| **4. Polish & launch (1.0)** | INS, SET, SEC, QA, REL | Insights, settings, security tests, Play Store release, case study |
| **5. v2** | V2-* | Auto-capture, team mode, and more (public order page moved to Phase 6) |
| **6. Customer side & trust** | PSEC, WEB, CAPX, GROW, P6QA, PLAN | Payment integrity, customer order page (no app needed), capacity and cutoffs, growth tools; security gate before going public |

---

# Phase 1 — Foundation

## Epic SETUP — Project setup

### SETUP-01 · Monorepo and Flutter project scaffold
**Size:** S · **Dep:** — · **Refs:** ARCH §3
Create the repo layout (`app/`, `supabase/`, `tools/`, `docs/`, `.github/`). Flutter app `app/` with package id `com.parchi.app` (rename later if needed), Android only, `minSdk 24`.
**Acceptance criteria**
- Folder structure matches ARCH §3, with empty feature folders containing `data/ domain/ presentation/`.
- `flutter run` launches a placeholder screen on an emulator.
- `.gitignore` covers `env/*.json` (not `env/example.json`), `supabase/functions/.env`, `*.jks`, `key.properties`, build outputs.
- `docs/` contains these five documents.

### SETUP-02 · Dependencies, lints, code generation
**Size:** S · **Dep:** SETUP-01 · **Refs:** ARCH §2
**Acceptance criteria**
- All packages from ARCH §2 added (pin compatible versions).
- Strict analysis options (`very_good_analysis` or equivalent) + `riverpod_lint`; `flutter analyze` passes with zero warnings.
- `build_runner` configured for freezed, json_serializable, riverpod_generator, drift; `dart run build_runner build` works.
- `tool/` script or Makefile targets: `gen`, `test`, `analyze`, `format`.

### SETUP-03 · Environment config and bootstrap
**Size:** S · **Dep:** SETUP-02 · **Refs:** ARCH §11, SEC §8
**Acceptance criteria**
- `Env` class reads `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `GOOGLE_WEB_CLIENT_ID`, `ENV` from `--dart-define-from-file`.
- `env/example.json` committed; real files ignored.
- `bootstrap.dart` initializes: Flutter binding, error handlers (`FlutterError.onError`, `PlatformDispatcher.onError`), timezone data (Asia/Karachi), Supabase, encrypted DB (stub until DB-01), then `runApp(ProviderScope(...))`.
- Missing env values fail fast with a clear error in debug.

### SETUP-04 · CI pipeline
**Size:** S · **Dep:** SETUP-02 · **Refs:** ARCH §12, SEC §8
**Acceptance criteria**
- `.github/workflows/ci.yml` on PR/push: format check, analyze, `flutter test`, `deno lint`/`deno test` for `supabase/functions`, gitleaks.
- CI passes on the scaffold.

### SETUP-05 · Router skeleton
**Size:** S · **Dep:** SETUP-02 · **Refs:** FE §4
**Acceptance criteria**
- `go_router` with all routes from FE §4 registered (placeholder screens).
- Shell route with bottom navigation (4 tabs + center FAB placeholder).
- Redirect logic stub: splash decides signed-out / onboarding / today (wired fully in AUTH-04).
- Deep link scheme `parchi://` configured in AndroidManifest.

## Epic DS — Design system

### DS-01 · Design tokens and preset themes
**Size:** M · **Dep:** SETUP-02 · **Refs:** FE §2.1, §2.2, §2.5
**Acceptance criteria**
- `AppTokens` `ThemeExtension` with every colour token in FE §2.1, spacing, radii, elevation.
- Five presets (light + dark each) defined as token sets; `ColorScheme` mapped from tokens.
- `ThemeController` (Riverpod) exposes mode (light/dark/system) and preset; persisted locally (moves to business settings in SET-03).
- No widget in the codebase uses `Colors.*` or hex literals outside `core/theme/` (add a CI grep check).

### DS-02 · Typography and fonts
**Size:** S · **Dep:** DS-01 · **Refs:** FE §2.4
**Acceptance criteria**
- Fraunces, Instrument Sans, IBM Plex Mono, Noto Nastaliq Urdu bundled in `assets/fonts/` with licenses in `assets/fonts/LICENSES/`.
- Text styles for every token in the type scale; Urdu variants applied automatically when locale is `ur` (size +1 for body, line height ×1.6, Nastaliq family, no uppercase stamps).
- Mono styles use tabular figures.

### DS-03 · Custom colour theme engine
**Size:** L · **Dep:** DS-01 · **Refs:** FE §2.3, ARCH §10
**Acceptance criteria**
- Given a brand and stamp colour, generates full light + dark token sets via `material_color_utilities` (HCT tonal palettes).
- `contrastRatio(a, b)` utility; automatic tone shifting until every text/background pair meets AA (4.5:1 body; 3:1 large).
- Returns a flag when colours were adjusted.
- Unit tests: 20 random colour pairs + edge cases (pure yellow, near-white, near-black) all produce AA-compliant themes.

### DS-04 · Contrast test for all themes
**Size:** S · **Dep:** DS-01, DS-03 · **Refs:** FE §2.1
**Acceptance criteria**
- Test iterates every preset (light + dark) and asserts AA for all defined text/background pairs (`ink/paper`, `ink/paperRaised`, `inkMuted/paper`, `onBrand/brand`, `onStamp/stamp`, `onHighlight/highlight`, `danger/dangerSoft`, `success/successSoft`, etc.).

### DS-05 · Localization setup (EN + UR, RTL)
**Size:** M · **Dep:** SETUP-02 · **Refs:** FE §6, PRD SET-1
**Acceptance criteria**
- ARB files `app_en.arb`, `app_ur.arb` with gen-l10n; `context.l10n` extension.
- Locale controller (Riverpod), persisted; switching locale rebuilds app instantly with RTL.
- Helpers: `formatMoney(paisa)`, `formatDate`, `formatTime`, relative day labels (Today/Tomorrow), all locale-aware; LTR isolation helper for numbers/phones.
- CI grep check fails on `EdgeInsets.only(left:` / `right:` and `Alignment.centerLeft/Right` in `lib/` (use directional versions).

### DS-06 · Core components I: buttons, inputs, headers, banners
**Size:** M · **Dep:** DS-01, DS-02 · **Refs:** FE §3.7
**Acceptance criteria**
- `ParchiButton` (primary/stamp/secondary/text, loading, disabled), `ParchiInput` (label above, error, helper, prefix like +92), `SectionHeader`, `EmptyState`, `OfflineBanner`, `SyncDot`, `QuantityStepper` (decimal support, long-press repeat), `WhatsAppButton`, `ConfirmDestructiveSheet`.
- Phosphor icons used; directional icons mirror in RTL.
- Widget tests for each component's states.

### DS-07 · Core components II: ParchiSlip, StatusStamp, PaymentTag, MoneyText
**Size:** L · **Dep:** DS-06 · **Refs:** FE §3.1–3.3
**Acceptance criteria**
- `ParchiSlip` with `compact`, `full`, `receipt` variants; perforated top edge (custom painter); dashed separator; overdue edge strip.
- `StatusStamp` with rotated rubber-stamp look, jittered border shape, all 7 statuses, EN/UR labels, press animation (respects reduce motion).
- `PaymentTag` (4 states), `MoneyText` (paisa → "Rs 3,200", tones, LTR isolation).
- Merged semantics label on `ParchiSlip` as in FE §3.1.
- Golden tests: slip in light/dark × LTR/RTL.

### DS-08 · Core components III: AiField, DayStrip, CaptureSheet
**Size:** M · **Dep:** DS-06 · **Refs:** FE §3.4–3.6
**Acceptance criteria**
- `AiField` wraps any input with confidence states (high/medium/low/missing), source-snippet popover, highlight clears on user edit.
- `DayStrip` with order-count dots, Today/Tomorrow labels, long-press month sheet.
- `CaptureSheet` with three options and the share tip.

### DS-09 · Illustrations and paper texture
**Size:** M · **Dep:** DS-01 · **Refs:** FE §2.7, §2.5
**Acceptance criteria**
- SVG line illustrations for: sign-in, onboarding business types (5), empty today, empty orders, empty customers, empty catalog, offline, queued capture, prep empty, success stamp. (Placeholders acceptable now; ticket REL-04 replaces with final art.)
- `flutter_svg` rendering recoloured from tokens.
- Optional paper noise texture; off in dark mode and when reduce-effects is on.

### DS-10 · Dev component gallery
**Size:** S · **Dep:** DS-07, DS-08 · **Refs:** FE §10
**Acceptance criteria**
- Debug-only route `/dev/gallery` showing every component in all states with toggles for theme mode, preset, locale, text scale.
- Not reachable in release builds.

## Epic DB — Local database

### DB-01 · Encrypted Drift database
**Size:** M · **Dep:** SETUP-03 · **Refs:** ARCH §4.2, SEC §7
**Acceptance criteria**
- Drift with SQLCipher; 256-bit key generated on first run and stored in `flutter_secure_storage`.
- `wipeLocalData()` closes DB, deletes file and key.
- Test: DB file is not readable as plain SQLite.

### DB-02 · Local tables, DAOs, and domain models
**Size:** L · **Dep:** DB-01 · **Refs:** ARCH §4.1, §4.2, §4.4
**Acceptance criteria**
- Drift tables mirror every synced table (money as `int` paisa) plus `outbox`, `sync_state`, `capture_drafts`, `prep_checks`.
- Indexes per ARCH §14.
- Freezed domain models and mappers (Drift row ↔ domain ↔ Supabase JSON incl. paisa ↔ numeric).
- Schema version 1 with migration strategy set up.
- Unit tests for mappers (money round-trip, enum mapping, nulls).

### DB-03 · Repository base with outbox writes
**Size:** M · **Dep:** DB-02 · **Refs:** ARCH §5 (Push 1)
**Acceptance criteria**
- Base repository: `upsert(row)` and `softDelete(id)` set `updated_at`, write the row, and append an outbox entry **in one transaction**.
- All reads filter `deleted_at IS NULL` and current `business_id`.
- Reactive `watch*` streams for lists.
- Tests with in-memory DB.

### DB-04 · Domain services: pricing, balances, payment status
**Size:** M · **Dep:** DB-02 · **Refs:** ARCH §4.4
**Acceptance criteria**
- Pure functions: line total, subtotal, total (min 0), paid, balance, payment status (unpaid/partial/paid/overpaid), customer khata (excludes cancelled).
- `orders.payment_status` cache recomputed on order/item/payment change.
- 100% unit test coverage of these functions, including refunds and cancelled orders.

## Epic BE — Backend foundation

### BE-01 · Supabase project and local dev
**Size:** S · **Dep:** SETUP-01 · **Refs:** ARCH §11
**Acceptance criteria**
- `supabase init`; local stack runs via CLI.
- Prod project created on Free tier (region closest to Pakistan available); URL/anon key in `env/prod.json` (ignored).
- README section on running local backend.

### BE-02 · Schema migration
**Size:** M · **Dep:** BE-01 · **Refs:** ARCH §4.1
**Acceptance criteria**
- Migration creates enums, all tables, indexes, `set_server_updated_at` trigger on each synced table, and `lww_guard` BEFORE UPDATE trigger (skip if incoming `updated_at` < existing).
- `supabase db reset` applies cleanly.

### BE-03 · RLS policies and integrity triggers
**Size:** M · **Dep:** BE-02 · **Refs:** SEC §3
**Acceptance criteria**
- `is_member`, `member_role` functions; RLS enabled on every table with policies from SEC §3; no anon access.
- `ai_daily_quota` column update revoked from `authenticated`.
- `assert_same_business` triggers on all child tables and optional references.
- Server-only tables (`ai_usage`, `ai_parse_log`) have RLS with no policies.

### BE-04 · RPC `create_business` with default templates
**Size:** M · **Dep:** BE-03 · **Refs:** SEC §3 (RPC), PRD MSG-3
**Acceptance criteria**
- Security definer function; rejects if caller already has a business; validates inputs.
- Inserts business, owner membership, and default templates (6 kinds × 3 languages: en, ur_roman, ur) in one transaction.
- Default template copy written (friendly, short) and reviewed by a native Urdu speaker.

### BE-05 · Storage bucket and policies
**Size:** S · **Dep:** BE-03 · **Refs:** SEC §4
**Acceptance criteria**
- Private bucket `payment-proofs`, 1 MB limit, JPEG/WebP only; policies from SEC §4.

### BE-06 · RLS and storage security test suite
**Size:** M · **Dep:** BE-03, BE-05 · **Refs:** SEC §10
**Acceptance criteria**
- Automated tests (Deno or SQL with `set request.jwt.claims`) create users A and B; A cannot select/insert/update B's rows in **every** table; anon gets nothing; cross-business references are rejected; storage path isolation holds; `ai_daily_quota` not updatable.
- Runs in CI against local Supabase.

### BE-07 · Keep-alive function and workflow
**Size:** S · **Dep:** BE-01 · **Refs:** ARCH §12, PRD §9
**Acceptance criteria**
- `keep-alive` edge function (no JWT) does `select 1`, returns `{ok:true}`.
- `.github/workflows/keep-alive.yml` runs every 3 days.

## Epic AUTH — Authentication

### AUTH-01 · Secure session storage
**Size:** S · **Dep:** SETUP-03 · **Refs:** SEC §2 (Session storage)
**Acceptance criteria**
- Custom Supabase `LocalStorage` backed by `flutter_secure_storage`.

### AUTH-02 · Google sign-in
**Size:** M · **Dep:** AUTH-01, BE-01 · **Refs:** SEC §2, PRD ACC-1
**Acceptance criteria**
- Native Google sign-in with nonce → `signInWithIdToken`.
- Google provider configured in Supabase; SHA-1/SHA-256 for debug and release registered.
- Cancel and error cases handled with friendly messages.

### AUTH-03 · Email sign-up, sign-in, verification, reset
**Size:** M · **Dep:** AUTH-01, BE-01 · **Refs:** SEC §2, FE §5.2
**Acceptance criteria**
- Sign up with email confirmation; verify-email screen with resend cooldown.
- Sign in; password reset via deep link `parchi://app/auth/reset` → new password screen.
- Password rules: min 8 chars, not in bundled common list.

### AUTH-04 · Sign-in screen UI and auth-aware routing
**Size:** M · **Dep:** AUTH-02, AUTH-03, DS-06 · **Refs:** FE §5.1, §5.2
**Acceptance criteria**
- Screen per FE §5.2 including language toggle.
- Router redirect: signed out → `/auth/sign-in`; signed in without business → onboarding; else `/today`. Pending share intent preserved through auth.

### AUTH-05 · Sign out and local wipe
**Size:** S · **Dep:** AUTH-04, DB-01 · **Refs:** SEC §2
**Acceptance criteria**
- Sign out clears session, wipes DB + key, caches, scheduled notifications, capture files; returns to sign-in.

## Epic ONB — Onboarding

### ONB-01 · Onboarding step 1: business details
**Size:** M · **Dep:** AUTH-04, BE-04 · **Refs:** FE §5.3, PRD ACC-2
**Acceptance criteria**
- Business name, type tiles (5), owner name, WhatsApp number (normalized to E.164 with PK default).
- Calls `create_business` RPC (online required for this step; clear message if offline).
- Business stored locally; current `business_id` provider available app-wide.

### ONB-02 · Onboarding step 2: starter products
**Size:** M · **Dep:** ONB-01, CAT-01 · **Refs:** PRD ACC-4
**Acceptance criteria**
- Type-specific suggestion chips (≥ 8 per type) defined in a config file; tapping adds product with editable price.
- Skippable.

### ONB-03 · Onboarding steps 3–4: look and AI privacy
**Size:** S · **Dep:** ONB-01, DS-01, DS-05 · **Refs:** FE §5.3, SEC §6
**Acceptance criteria**
- Language, mode, preset with live mini parchi preview.
- AI explanation screen with "Use AI to read orders" toggle (default on).
- Final "READY" stamp animation → `/today`.

---

# Phase 2 — Core loop (Alpha)

## Epic CAT — Catalog

### CAT-01 · Product and variant repository
**Size:** S · **Dep:** DB-03 · **Refs:** PRD CAT-1, CAT-2
**Acceptance criteria**
- CRUD with soft delete; variants ordered; aliases stored as list; validation (name length, price ≥ 0).

### CAT-02 · Catalog list screen
**Size:** M · **Dep:** CAT-01, DS-07 · **Refs:** FE §5.15, PRD CAT-5
**Acceptance criteria**
- List with photo/initial, name, price range, variant count; search; reorder by drag; archived filter.
- Empty state.

### CAT-03 · Product editor
**Size:** M · **Dep:** CAT-01 · **Refs:** FE §5.15, PRD CAT-1…4
**Acceptance criteria**
- All fields incl. Urdu name, unit (custom label), photo (local only, compressed), variants (add/reorder/delete), aliases chip input, daily capacity, active toggle.
- Validation messages inline.

## Epic CUS — Customers

### CUS-01 · Phone normalization utility
**Size:** S · **Dep:** SETUP-02 · **Refs:** PRD CUS-2
**Acceptance criteria**
- Normalizes `0300-1234567`, `03001234567`, `+92 300 1234567`, `923001234567`, landlines → E.164; invalid → null.
- Formats for display (`0300 1234567`). Unit tests for 20+ formats.

### CUS-02 · Customer and address repository
**Size:** S · **Dep:** DB-03, CUS-01 · **Refs:** PRD CUS-1…4
**Acceptance criteria**
- CRUD; unique phone per business enforced locally (merge prompt on conflict); default address logic; fuzzy name search (case/diacritic-insensitive, Levenshtein ≤ 2).

### CUS-03 · Customers list
**Size:** M · **Dep:** CUS-02, DB-04 · **Refs:** FE §5.14, PRD CUS-6
**Acceptance criteria**
- Name, phone, order count, outstanding; sorts (recent/name/most due); search.

### CUS-04 · Customer detail and edit
**Size:** M · **Dep:** CUS-03 · **Refs:** FE §5.14, PRD CUS-3, CUS-4
**Acceptance criteria**
- Khata panel, addresses (add/edit, maps link), notes, order history, call/WhatsApp buttons, "New order for X".

### CUS-05 · Pick from phone contacts
**Size:** S · **Dep:** CUS-04 · **Refs:** PRD CUS-5, SEC §7
**Acceptance criteria**
- System single-contact picker (no READ_CONTACTS permission); fills name + normalized phone.

## Epic ORD — Orders

### ORD-01 · Order repository and numbering
**Size:** M · **Dep:** DB-03, DB-04 · **Refs:** ARCH §4.5, PRD ORD-1
**Acceptance criteria**
- Create/update order with items in one transaction; snapshots of item/variant names; totals recomputed; order number = local max + 1.
- Status transitions per PRD ORD-2 (forward any, back one step, cancel with reason) enforced in a domain service with tests; sets `confirmed_at`, `delivered_at`.

### ORD-02 · Manual order form
**Size:** L · **Dep:** ORD-01, CAT-01, CUS-02, DS-08 · **Refs:** FE §5.10, PRD CAP-4, ORD-5
**Acceptance criteria**
- Customer search-or-create; item picker sheet (search, variant select, quantity stepper, custom note); custom free-text items with manual price; delivery/pickup, date, time window (presets from settings), address (choose saved or new); delivery charge default; discount; notes; live total.
- Reused for editing existing orders.

### ORD-03 · Orders list (Upcoming / All) with filters and search
**Size:** L · **Dep:** ORD-01, DS-07 · **Refs:** FE §5.5, PRD ORD-4
**Acceptance criteria**
- Day-grouped headers with count and sum; filter chips; search; swipe to advance status with undo; long-press quick actions.
- Smooth with 2,000 seeded orders (profile mode, no jank).

### ORD-04 · Calendar view
**Size:** M · **Dep:** ORD-03 · **Refs:** FE §5.5
**Acceptance criteria**
- Month grid with stamp dots; tap day → sheet with that day's slips; RTL-correct.

### ORD-05 · Order detail screen
**Size:** L · **Dep:** ORD-01, DS-07 · **Refs:** FE §5.6, PRD ORD-1…3
**Acceptance criteria**
- Full slip header, status rail with stamp animation, items/delivery/money/messages/original-message sections, sticky footer actions, overflow menu (edit, duplicate, cancel, delete).
- Messages and payment sections may show placeholders until MSG/PAY epics.

### ORD-06 · Today screen
**Size:** L · **Dep:** ORD-03 · **Refs:** FE §5.4
**Acceptance criteria**
- Greeting, at-a-glance sentence, prep/delivery buttons (link to placeholders), "Needs attention" section, orders grouped by time window and pickup, `DayStrip` in app bar, empty state, pull-to-refresh.

### ORD-07 · Duplicate order
**Size:** S · **Dep:** ORD-05 · **Refs:** PRD ORD-6
**Acceptance criteria**
- Copies customer, items, delivery type, address; asks for new date; status New; new number.

### ORD-08 · Capacity warnings
**Size:** S · **Dep:** ORD-02, CAT-03 · **Refs:** PRD CAT-4, ORD-8
**Acceptance criteria**
- On save (manual and review), compute per-product quantity for the date (excluding cancelled); warn inline when exceeding capacity; allow override.

## Epic AI — AI parsing backend

### AI-01 · Edge function scaffold and shared utilities
**Size:** M · **Dep:** BE-03 · **Refs:** ARCH §6.3, SEC §5
**Acceptance criteria**
- `_shared/`: auth helper (JWT → user → business_id via membership), error helper with stable codes, request size guard, zod schemas, logger that refuses PII fields.
- `parse-order` function skeleton returns `invalid_input` on bad payloads; `deno test` covers guards.

### AI-02 · Quota enforcement
**Size:** S · **Dep:** AI-01 · **Refs:** SEC §5 (Quota)
**Acceptance criteria**
- Atomic daily counter per business (Asia/Karachi day); returns `429 quota_exceeded` when over `ai_daily_quota`; tested.

### AI-03 · Provider abstraction + Gemini implementation
**Size:** M · **Dep:** AI-01 · **Refs:** ARCH §6.3
**Acceptance criteria**
- `OrderParser` interface; `GeminiParser` using structured JSON output (response schema), text and inline audio.
- `GEMINI_API_KEY`, `AI_MODEL` (comma list) and optional `GROQ_API_KEY` from secrets; free-tier fallback chain per ARCH §6.3. Timeout 15 s per provider; any provider failure moves to the next model; all spent → `503 ai_busy` with `retryAfter`.
- Mock provider for tests.

### AI-04 · Prompt and catalog injection
**Size:** M · **Dep:** AI-03 · **Refs:** ARCH §6.4, SEC §6
**Acceptance criteria**
- System instruction per ARCH §6.4 in `prompt.ts` (untrusted-data rule, vocabulary, date rules, confidence rules, variant-vs-quantity rule, never output prices).
- Catalog loaded server-side and compacted; today's date/weekday in Asia/Karachi included.

### AI-05 · Output validation and sanitization
**Size:** S · **Dep:** AI-04 · **Refs:** ARCH §6.3 step 6, §6.5
**Acceptance criteria**
- Response validated against the ARCH §6.5 schema; unknown fields dropped; foreign `productId`/`variantId` nulled; quantity clamp; date range check; metadata logged to `ai_parse_log` without content.

### AI-06 · AI evaluation harness and test set
**Size:** L · **Dep:** AI-05 · **Refs:** ARCH §6.8, PRD §10
**Acceptance criteria**
- `tools/ai-eval/cases.jsonl` with ≥ 60 cases now (grow to ≥ 100 in QA-04): Roman Urdu, Urdu script, English, mixed; relative dates; multi-item; variant-vs-quantity; pickup vs delivery; not-an-order; 10 prompt-injection cases; 5 audio cases.
- Fixture catalogs for bakery, food, clothing.
- `run.ts` outputs per-field accuracy Markdown report.
- Baseline report committed; ≥ 85% at this stage.

## Epic CAP — Capture (app side)

### CAP-01 · Share intent intake
**Size:** M · **Dep:** SETUP-05, DB-02 · **Refs:** ARCH §6.1, PRD CAP-1…3, SEC §7
**Acceptance criteria**
- Manifest intent filters for `text/plain`, `audio/*`, `image/*` (SEND and SEND_MULTIPLE); `<queries>` not needed here.
- Cold start and warm start both handled; multiple texts joined.
- Validates MIME and size (audio ≤ 5 MB / 3 min, image ≤ 15 MB), copies to app-private cache.
- Text/audio → `capture_drafts` → navigate to review; image → payment flow (stub until PAY-04).
- Works when signed out (queued until sign-in).

### CAP-02 · Pre-processing: WhatsApp format + phone redaction
**Size:** M · **Dep:** CAP-01, CUS-01 · **Refs:** ARCH §6.2
**Acceptance criteria**
- Parses both WhatsApp copy formats; extracts sender name hint; strips timestamps.
- Redacts phone numbers to tokens with local mapping; restores tokens after parse.
- 4,000-char cap with user notice.
- Unit tests with 20+ real-style samples.

### CAP-03 · Parse client and draft state machine
**Size:** M · **Dep:** CAP-02, AI-05 · **Refs:** ARCH §6.7, PRD CAP-13
**Acceptance criteria**
- Draft states `queued → parsing → ready_for_review | failed`, plus `saved`/`discarded`.
- Calls `parse-order` with timeouts; maps error codes to user messages; backoff for `ai_busy`; "server waking up" handling.
- Offline → stays queued; WorkManager job processes queue when connected and posts notification (REM-04).
- If AI reading disabled in settings → straight to manual form with raw text.

### CAP-04 · Review screen
**Size:** L · **Dep:** CAP-03, ORD-02, DS-08 · **Refs:** FE §5.8, ARCH §6.6, PRD CAP-5…12, CAP-14
**Acceptance criteria**
- Layout per FE §5.8 with `AiField` confidence highlighting and source snippets.
- Customer matching (phone token → exact, else fuzzy top 3), must pick or create.
- Items priced from catalog; unmatched items with "Pick item" / "Add as custom".
- Missing-fields panel with "Ask customer" (opens WhatsApp with ask_missing_info template — stub until MSG-03).
- Not-an-order state; parsing skeleton; queued state; error/quota state with manual fallback.
- Save creates order/items/customer/address atomically; draft → `saved`; snackbar with "Send confirmation".
- Re-read and Fill manually in overflow.
- Widget tests for each state.

### CAP-05 · Paste screen and capture sheet wiring
**Size:** S · **Dep:** CAP-03, DS-08 · **Refs:** FE §3.6, §5.7
**Acceptance criteria**
- FAB opens `CaptureSheet`; paste screen with clipboard chip; audio file picker → draft; manual → ORD-02.

### CAP-06 · Capture queue screen
**Size:** S · **Dep:** CAP-03 · **Refs:** FE §5.9
**Acceptance criteria**
- Lists drafts with status chips; tap → review; swipe to discard (deletes cached audio).
- "Needs attention" on Today links here when drafts are pending.

### CAP-07 · Voice note playback on review
**Size:** S · **Dep:** CAP-04 · **Refs:** PRD CAP-2, CAP-12
**Acceptance criteria**
- Play/pause/seek of the local audio on review and order detail (while file exists); transcript shown; audio deleted after save/discard per SEC §9.

---

# Phase 3 — Run the day (Beta)

## Epic SYNC — Cloud sync

### SYNC-01 · Push engine
**Size:** L · **Dep:** DB-03, BE-03 · **Refs:** ARCH §5 (Push)
**Acceptance criteria**
- Processes outbox in order, batches per table (≤ 100), PostgREST upsert; paisa → numeric conversion.
- Backoff schedule; 4xx validation failures marked failed with error stored; 401 triggers session refresh.
- Idempotent (re-push safe). Tests with fake remote.

### SYNC-02 · Pull engine
**Size:** L · **Dep:** SYNC-01 · **Refs:** ARCH §5 (Pull)
**Acceptance criteria**
- Dependency-ordered tables, cursor per table, paging 500, LWW merge, skip rows with pending outbox.
- Fresh install on a second device restores all data.
- Tests: conflict scenarios (local newer, remote newer, delete vs edit).

### SYNC-03 · Sync scheduler and status UI
**Size:** M · **Dep:** SYNC-02, DS-06 · **Refs:** ARCH §5 (Triggers), PRD SET-8
**Acceptance criteria**
- Triggers: app start, resume, connectivity regained, debounced after writes, WorkManager every 15 min.
- `SyncDot` reflects state; Settings → Sync shows last synced, pending count, failed items with retry, "Sync now".
- `OfflineBanner` driven by connectivity.

### SYNC-04 · Payment proof upload during sync
**Size:** S · **Dep:** SYNC-01, PAY-04 · **Refs:** ARCH §7 step 6, SEC §4
**Acceptance criteria**
- Pending proofs uploaded to `payment-proofs/{business_id}/{payment_id}.jpg`; local copy removed after success; viewing uses signed URLs or cached file.

## Epic PAY — Payments

### PAY-01 · Payment repository
**Size:** S · **Dep:** DB-04 · **Refs:** PRD PAY-1, PAY-4
**Acceptance criteria**
- CRUD with soft delete; recomputes order payment status and customer khata; duplicate TID lookup query.

### PAY-02 · Record payment screen
**Size:** M · **Dep:** PAY-01, DS-06 · **Refs:** FE §5.11, PRD PAY-1, PAY-3
**Acceptance criteria**
- Fields per FE §5.11 with quick amount chips; duplicate-TID blocking dialog; accessible from order detail, delivery list, and customer khata.

### PAY-03 · OCR parsers for payment screenshots
**Size:** L · **Dep:** SETUP-02 · **Refs:** ARCH §7
**Acceptance criteria**
- ML Kit text recognition wrapper.
- Parsers for JazzCash, Easypaisa, bank/Raast/IBFT, generic fallback: amount, transaction ID, date/time, method, each with confidence.
- Unit tests with ≥ 15 recorded OCR text fixtures (anonymized).

### PAY-04 · Screenshot flow (attach + share-in)
**Size:** M · **Dep:** PAY-02, PAY-03, CAP-01 · **Refs:** FE §5.11, PRD PAY-2, PAY-6
**Acceptance criteria**
- Attach from picker/camera → compress (≤ 1280 px, JPEG q70, EXIF stripped) → OCR → pre-fill with `AiField` highlights.
- Shared image with no order → "Which order is this for?" suggestions (same customer name if detected, unpaid, nearest date).

### PAY-05 · Customer khata view
**Size:** S · **Dep:** PAY-01, CUS-04 · **Refs:** PRD CUS-4, PAY-4
**Acceptance criteria**
- Khata panel lists unpaid/partial orders with balances; "Record payment" per order; "Send payment reminder" (MSG).

## Epic PRP — Prep list

### PRP-01 · Prep aggregation service
**Size:** M · **Dep:** ORD-01 · **Refs:** PRD PRP-1, PRP-2, PRP-3
**Acceptance criteria**
- SQL/Drift query aggregating items by product+variant (free-text items by normalized name) for a date and statuses (new optional, confirmed, preparing); notes with order numbers; optional grouping by time window.
- Unit tests incl. cancelled excluded, custom items, decimals (kg).

### PRP-02 · Prep list screen
**Size:** M · **Dep:** PRP-01, DS-07 · **Refs:** FE §5.12, PRD PRP-4
**Acceptance criteria**
- Layout per FE §5.12; tick-off with strike animation stored in `prep_checks`; NEW stamps; toggles; empty state.

### PRP-03 · Share prep list
**Size:** S · **Dep:** PRP-02 · **Refs:** PRD PRP-5
**Acceptance criteria**
- Share as image (kitchen-ticket styled, rendered offscreen) and as plain text via share sheet.

## Epic DLV — Delivery list

### DLV-01 · Delivery list screen
**Size:** M · **Dep:** ORD-01, PAY-01 · **Refs:** FE §5.13, PRD DLV-1, DLV-4
**Acceptance criteria**
- Sections by window + pickup; row actions Map/Call/WhatsApp; collect amounts; summary totals.

### DLV-02 · Mark delivered and collect
**Size:** S · **Dep:** DLV-01, PAY-02 · **Refs:** PRD DLV-2
**Acceptance criteria**
- Delivered sheet: full / different amount / not collected → status Delivered + cash payment(final) recorded as chosen.

### DLV-03 · Send list to rider
**Size:** S · **Dep:** DLV-01 · **Refs:** PRD DLV-3
**Acceptance criteria**
- Formatted text (order #, customer, phone, address, maps link, window, collect amount) shared via WhatsApp/share sheet; Urdu/English per locale.

## Epic MSG — Customer messages

### MSG-01 · Template engine
**Size:** S · **Dep:** DB-02 · **Refs:** ARCH §8, PRD MSG-2
**Acceptance criteria**
- Renders all placeholders; `{items}` multi-line; money format; missing values → empty, never `{raw}`. Unit tests.

### MSG-02 · WhatsApp launcher
**Size:** M · **Dep:** CUS-01 · **Refs:** ARCH §8, PRD MSG-4, SET-3
**Acceptance criteria**
- `wa.me` link; WhatsApp Business via platform channel with `setPackage("com.whatsapp.w4b")` when selected and installed; fallback chain; `<queries>` in manifest; no phone → share sheet.
- Writes `message_log` on launch.

### MSG-03 · Message actions on orders
**Size:** M · **Dep:** MSG-01, MSG-02, ORD-05 · **Refs:** FE §5.6, PRD MSG-5, MSG-6
**Acceptance criteria**
- Order detail messages section: suggested next message, all templates list, sent log.
- Contextual suggestions: after save (confirmation), on Ready, on delivered with balance (payment reminder); review screen "Ask customer" wired.

### MSG-04 · Templates management
**Size:** M · **Dep:** MSG-01 · **Refs:** FE §5.17, PRD MSG-1, MSG-3
**Acceptance criteria**
- List by kind and language; editor with placeholder chips and live preview; custom templates; restore defaults.

## Epic REM — Seller reminders

### REM-01 · Notification infrastructure
**Size:** M · **Dep:** SETUP-03 · **Refs:** ARCH §9
**Acceptance criteria**
- `flutter_local_notifications` channels (Summaries, Order reminders, Capture); POST_NOTIFICATIONS requested in context; tap deep links via router.

### REM-02 · Morning and evening summaries
**Size:** M · **Dep:** REM-01, ORD-01, PAY-01 · **Refs:** ARCH §9, PRD REM-1, REM-2
**Acceptance criteria**
- WorkManager one-off tasks compute text from Drift and notify; reschedule next day; respect settings and locale; no notification when there's nothing to say.

### REM-03 · Pre-window order reminders
**Size:** S · **Dep:** REM-01, ORD-01 · **Refs:** PRD REM-3
**Acceptance criteria**
- Scheduled on save/update for orders with a window and status before Ready; cancelled when Ready/Delivered/Cancelled or rescheduled.

### REM-04 · Capture-ready notifications
**Size:** S · **Dep:** REM-01, CAP-03 · **Refs:** PRD REM-4
**Acceptance criteria**
- When a queued draft becomes ready (or fails), notify; tap opens review/queue.

---

# Phase 4 — Polish and launch (1.0)

## Epic INS — Insights

### INS-01 · Insights queries
**Size:** M · **Dep:** ORD-01, PAY-01 · **Refs:** PRD INS-1…5
**Acceptance criteria**
- Drift SQL for revenue (delivered), order count, AOV, outstanding, best sellers (qty/revenue), top customers, repeat rate, orders by weekday, for a date range. Tests with seeded data.

### INS-02 · Insights screen
**Size:** M · **Dep:** INS-01, DS-07 · **Refs:** FE §5.16
**Acceptance criteria**
- Ledger-style summary with dotted leaders; bar charts; period switcher; RTL-correct charts.

## Epic SET — Settings

### SET-01 · Settings hub and business profile
**Size:** S · **Dep:** ONB-01 · **Refs:** FE §5.18, PRD SET-4
**Acceptance criteria**
- Grouped settings list; business profile edit; default delivery charge; time-window presets editor.

### SET-02 · Language setting
**Size:** S · **Dep:** DS-05 · **Refs:** PRD SET-1
**Acceptance criteria**
- Switch EN/UR instantly; stored in business settings (synced) with local override.

### SET-03 · Appearance and custom colours UI
**Size:** M · **Dep:** DS-03 · **Refs:** FE §2.3, §5.18, PRD SET-2
**Acceptance criteria**
- Mode, preset carousel with live preview, custom colour editor (swatch grid + HSV picker), adjusted-colour note, reset, reduce motion, paper texture toggle. Saved to `businesses.settings.theme`.

### SET-04 · WhatsApp, reminders, privacy & AI settings
**Size:** S · **Dep:** MSG-02, REM-02, CAP-03 · **Refs:** PRD SET-3, SET-5, SET-10
**Acceptance criteria**
- WhatsApp app choice (disabled option if not installed); reminder times/toggles; privacy & AI explanation with toggle.

### SET-05 · App lock and screen privacy
**Size:** M · **Dep:** SETUP-03 · **Refs:** SEC §7, PRD SET-6
**Acceptance criteria**
- Biometric/device credential lock on open and after 5 min background; FLAG_SECURE toggle; lock screen always secure.

### SET-06 · CSV export
**Size:** S · **Dep:** ORD-01, PAY-01, CUS-02 · **Refs:** PRD SET-7, SEC §9
**Acceptance criteria**
- Exports orders, items, customers, payments as CSVs (UTF-8 with BOM for Excel Urdu support) in a zip via share sheet.

### SET-07 · Account deletion
**Size:** M · **Dep:** AUTH-05, BE-05 · **Refs:** SEC §9 (Account deletion), PRD ACC-5, SET-9
**Acceptance criteria**
- `delete-account` edge function (owner check, storage purge, cascade delete, auth user delete, idempotent) with tests.
- In-app flow: explanation → type business name → re-auth → delete → local wipe → sign-in screen.

## Epic SEC — Security hardening

### SEC-01 · Release hardening
**Size:** S · **Dep:** — · **Refs:** SEC §7
**Acceptance criteria**
- `allowBackup=false`, cleartext off, only main activity exported, R8 + obfuscation, no debug logs in release.

### SEC-02 · Security checklist pass
**Size:** M · **Dep:** most of Phase 3 · **Refs:** SEC §10
**Acceptance criteria**
- Every item in SEC §10 checked and documented in `docs/security-review.md` with evidence (test names, screenshots, commands).

### SEC-03 · Backup workflow
**Size:** S · **Dep:** BE-02 · **Refs:** ARCH §12, SEC §8
**Acceptance criteria**
- Weekly `pg_dump` → `age` encryption → artifact (30-day retention); restore procedure documented and tested once on local Supabase.

## Epic QA — Quality

### QA-01 · Golden tests for key screens
**Size:** M · **Dep:** screens done · **Refs:** FE §6, §10
**Acceptance criteria**
- Today, Order detail, Review, Prep list, Delivery list: light LTR, dark LTR, light RTL (Urdu); text scale 1.0 and 1.8 for Review.

### QA-02 · Integration tests
**Size:** M · **Dep:** CAP-04, SYNC-02 · **Refs:** ARCH §13
**Acceptance criteria**
- E2E: share text → review (mock AI) → save → visible in Today; offline capture → reconnect → parsed → notification; record payment → balance updates.

### QA-03 · Performance pass
**Size:** S · **Dep:** Phase 3 · **Refs:** PRD §8
**Acceptance criteria**
- Seed 2,000 orders; profile cold start (< 2.5 s mid-range), list scrolling (no frames > 16 ms in typical scroll), DB query times; fixes recorded.

### QA-04 · AI eval to target
**Size:** M · **Dep:** AI-06 · **Refs:** PRD §10
**Acceptance criteria**
- Test set ≥ 100 cases including real anonymized messages from beta sellers; prompt iterated until ≥ 90% field accuracy; final report saved for the case study.

### QA-05 · Beta with real sellers
**Size:** L (calendar time) · **Dep:** Phase 3 · **Refs:** PRD §10, §12
**Acceptance criteria**
- Play Console closed testing with 3–5 sellers; feedback log; top issues fixed or ticketed; metrics from PRD §10 collected.

## Epic REL — Release

### REL-01 · App identity
**Size:** S · **Dep:** DS-01 · **Refs:** PRD (name note)
**Acceptance criteria**
- Final name checked on Play Store; adaptive launcher icon (stamp mark on paper), monochrome icon (Android 13), splash.

### REL-02 · Privacy policy and deletion page
**Size:** S · **Dep:** SET-07 · **Refs:** SEC §9
**Acceptance criteria**
- Privacy policy and account-deletion instructions hosted on GitHub Pages; linked in app and Play listing. (Phase 6 adds a customer section: WEB-08.)

### REL-03 · Play Store listing and Data safety
**Size:** M · **Dep:** REL-01, REL-02 · **Refs:** SEC §9 (Data safety)
**Acceptance criteria**
- Signed AAB via release workflow; Data safety form per SEC §9; screenshots (EN + UR) and feature graphic using the app's design language; content rating; production release.

### REL-04 · Final illustrations
**Size:** M · **Dep:** DS-09 · **Refs:** FE §2.7
**Acceptance criteria**
- All placeholder illustrations replaced with final consistent line art.

### REL-05 · Portfolio assets
**Size:** M · **Dep:** QA-05 · **Refs:** PRD §10
**Acceptance criteria**
- 60-second demo video (messy WhatsApp chat → share → review → saved → prep list).
- Case study page: problem, approach, architecture diagram, AI accuracy report, beta metrics, testimonials, screenshots.
- README with architecture overview and setup.

---

# Phase 5 — v2 (full specs)

Build after 1.0, prioritized by beta feedback. Suggested order: V2-F, V2-G, V2-A, V2-D, V2-B, V2-C, V2-E, V2-H.

## V2-A — Auto-capture from WhatsApp notifications (opt-in)

> **Skipped (owner decision, 2026-10-25):** reading notifications is too privacy-sensitive, and orders will arrive in the app directly (Phase 6 web orders). Don't build.

### V2-A-01 · Native notification listener plugin
**Size:** L · **Refs:** PRD §7
Kotlin `NotificationListenerService` exposed via platform channel / event channel.
**Acceptance criteria**
- Listens only to `com.whatsapp` and `com.whatsapp.w4b`; extracts sender title and message text (incl. `MessagingStyle` messages); ignores group chats by default (setting), media placeholders, and own messages.
- Events persisted in a local `inbox_candidates` table (sender, text, received_at, conversation key) even when Flutter isn't running (write via a small native SQLite or queue then import on app start).
- No network calls from the native layer.

### V2-A-02 · Opt-in flow and disclosure
**Size:** S · **Refs:** SEC §7
**Acceptance criteria**
- Prominent in-app disclosure screen (what is read, that it stays on device until the seller chooses to add it), then deep link to system Notification Access settings; status detection; easy turn-off.

### V2-A-03 · On-device order likelihood filter
**Size:** M
**Acceptance criteria**
- Rule-based scorer (keywords in EN/Roman Urdu/Urdu: order, chahiye, bhej dein, cake, pound, kg, delivery, advance, catalog product names and aliases; numbers + date words) → only candidates above threshold shown. Unit tests on 50 samples; target precision ≥ 80%.
- Consecutive messages from the same sender within 10 minutes merged into one candidate.

### V2-A-04 · Inbox screen
**Size:** M
**Acceptance criteria**
- "Inbox" tab section on Today: candidates with sender and preview; actions: Add as order (→ draft → review, sender name as customer hint), Not an order, Mute this contact.
- Candidates auto-expire after 7 days.

## V2-B — Public order page

> **Moved to Phase 6** (epic WEB), expanded with the security design in SEC §11. Kept here for history; don't build these.

### V2-B-01 · Data model and settings
**Size:** M
**Acceptance criteria**
- `businesses.public_slug` (unique), `public_page_enabled`, products `is_public`; `web_orders` staging table (no RLS read for anon; insert only via function).
- Settings screen to enable, choose slug, pick visible products, write intro text; share link.

### V2-B-02 · Public page (static web)
**Size:** L
**Acceptance criteria**
- Lightweight static site (vanilla or small framework) on GitHub Pages / Cloudflare Pages free; fetches menu via a public read-only edge function `public-menu?slug=`; theme follows seller's colours; EN/UR.
- Order form: name, phone, items with quantities, date, delivery/pickup, address, notes.

### V2-B-03 · Order intake function and spam protection
**Size:** M · **Refs:** SEC §5
**Acceptance criteria**
- `public-order` function validates payload, verifies Cloudflare Turnstile token (free), rate-limits per IP and per slug, inserts into `web_orders` with source `web`.
- App pulls web orders into drafts (status ready_for_review, no AI needed) and notifies.

## V2-C — Ingredient planning

### V2-C-01 · Ingredients and recipes
**Size:** M
**Acceptance criteria**
- Tables `ingredients(id, business_id, name, unit)` and `recipe_lines(variant_id or product_id, ingredient_id, quantity_per_unit)`; RLS like other tenant tables; recipe editor on product screen.

### V2-C-02 · Shopping list
**Size:** M
**Acceptance criteria**
- For a date range, multiply recipe lines by prep quantities; aggregate by ingredient with unit conversion (g/kg, ml/L, pieces); share as text; tick-off list.

## V2-D — Team mode

> **Skipped (owner decision, 2026-10-25):** single-seller app for now. Don't build unless asked.

### V2-D-01 · Invitations and membership
**Size:** L · **Refs:** SEC §3 (v2 role matrix)
**Acceptance criteria**
- `business_invites(code, role, expires_at, created_by)`; owner creates invite link/code; invitee signs in and redeems via RPC; owner can list/remove members and change roles.

### V2-D-02 · Role-based policies
**Size:** L · **Refs:** SEC §3
**Acceptance criteria**
- Policies updated per role matrix; `orders.assigned_rider_id`; rider-scoped views; full RLS test suite extended for each role.

### V2-D-03 · Server-side order numbering
**Size:** S · **Refs:** ARCH §4.5
**Acceptance criteria**
- RPC/sequence assigns order numbers on first sync; local temporary numbers shown as "Draft #" until assigned.

### V2-D-04 · Rider mode UI
**Size:** M
**Acceptance criteria**
- Rider sees only assigned deliveries for today: map/call/WhatsApp, mark delivered, record cash; no prices beyond amount to collect.

### V2-D-05 · Helper mode UI
**Size:** S
**Acceptance criteria**
- UI hides insights, catalog editing, deletes, settings per role.

## V2-E — Monthly report PDF

### V2-E-01 · Report generation
**Size:** M
**Acceptance criteria**
- PDF with business header, month summary (ledger style), best sellers chart, top customers, outstanding list; EN/UR (Urdu font embedded); share/save.

## V2-F — Home screen widget

### V2-F-01 · Today widget
**Size:** M
**Acceptance criteria**
- `home_widget` Android widget: today's order count, next delivery, cash to collect, "+ New order" button deep link; updates after writes and on summary tasks; respects theme colours.

## V2-G — Repeat orders, expenses, profit

### V2-G-01 · Repeat last order
**Size:** S
**Acceptance criteria**
- Customer detail and capture review offer "Same as last time" → prefilled new order with new date.

### V2-G-02 · Expense log
**Size:** M
**Acceptance criteria**
- `expenses(id, business_id, date, category, amount, note, receipt_path)` with RLS; quick add; categories (ingredients, packaging, delivery, other); list and monthly totals.

### V2-G-03 · Profit view
**Size:** S
**Acceptance criteria**
- Insights shows revenue − expenses per month with a simple chart.

## V2-H — WhatsApp Cloud API automation (optional, NOT free)

> Spec only. Meta charges for most business-initiated template messages and requires business verification. Build only if the project moves beyond free.

### V2-H-01 · Integration design
> **Done:** `docs/whatsapp-cloud-api.md`. V2-H-02 stays unbuilt (paid).

**Size:** M
**Acceptance criteria**
- Document: Meta app setup, phone number registration, template approval for confirmation/reminder/ready messages, webhook edge function for delivery status, per-business credential storage (encrypted, server-side only), cost estimate per month.

### V2-H-02 · Automatic messages
**Size:** L
**Acceptance criteria**
- Toggle per message kind; edge function sends approved templates on status change; delivery status shown in message log; fallback to click-to-chat on failure.

---

# Phase 6 — Customer side and trust

Refs: PRD §6.12, ARCH §16, SEC §11, FE §11–12. Order: **PSEC first** (it fixes how payments work today), then WEB, CAPX, GROW, then V2-C/V2-G (profit), and PLAN only after the portfolio-or-business decision (PRD open question 4). **The order page must not be made public until P6QA-01…03 pass.**

## Epic PSEC — Payment integrity

### PSEC-01 · Block duplicate transaction IDs (phone + server)
**Size:** M · **Dep:** PAY-02, SYNC-02 · **Refs:** PRD PAY-7, ARCH §16.2, SEC §11.5
**Acceptance criteria**
- Shared normalisation (trim, upper-case, remove spaces and dashes) in Dart and SQL, with shared test vectors.
- Migration: `transaction_ref_norm` generated column + unique partial index per business (not deleted; "not rejected" added with PSEC-04). Drift: same column (schema v4) with a non-unique lookup index (see ARCH §16.2 for why); repository refuses duplicates; phones holding old duplicates upgrade without errors. Existing server duplicates resolved before the index (owner chose: soft-delete the newer copy).
- Record payment: duplicate → blocking sheet (FE §12.3) with "Open that payment" / "Change the ID"; **"Save anyway" removed**.
- Sync: a server `23505` on push → outbox entry failed with `duplicate_reference`, shown on the order and in Settings → Sync; never retried blindly.
- Tests: unit (normalisation), repository (local block), widget (no save path), sync (server conflict), SQL suite (two inserts with refs `TX-123` and `tx 123` → second fails).

### PSEC-02 · Same screenshot used twice
**Size:** S · **Dep:** PSEC-01 · **Refs:** PRD PAY-7, SEC §11.5
**Acceptance criteria**
- SHA-256 of the compressed proof stored as `proof_sha256` (Drift + server), unique per business.
- Attaching an already-used image shows the blocking sheet with the existing payment.
- Known gap documented: re-cropped/re-saved images aren't caught (perceptual hash later).

### PSEC-03 · Suspicious-payment checks
**Size:** M · **Dep:** PSEC-01, PAY-03 · **Refs:** PRD PAY-8, FE §12.3
**Acceptance criteria**
- Flags: screenshot date before the order was created; amount ≠ balance due (over or under by more than Rs 1); TID missing/unreadable; method on screenshot ≠ chosen method.
- Flags stored on the payment, shown as "Needs checking" with plain reasons on the payment and the order; never block saving on their own; never auto-verify.
- Unit tests with OCR fixtures for each flag; widget test for the chips.

### PSEC-04 · Verification state and balances
**Size:** M · **Dep:** PSEC-01 · **Refs:** PRD PAY-9, ARCH §16.2
**Acceptance criteria**
- `verification` (verified/unverified/rejected) and `source` (seller/customer) on payments, Drift + server; seller-recorded payments default verified.
- Balances, payment status, khata, insights and delivery "collect" use **verified only**; unverified shown as "claimed, not checked".
- Verify (with "I checked it in my app" confirmation) and Reject (reason) actions; rejected payments don't count for duplicates.
- Domain tests for every balance/insight path; golden for the unverified payment row.

### PSEC-05 · Tamper-evident payment history
**Size:** M · **Dep:** PSEC-04 · **Refs:** PRD PAY-10, SEC §11.5
**Acceptance criteria**
- `payment_events` table + security-definer trigger on payments (created/edited/verified/rejected/deleted), RLS read for members, no write grants for any role.
- App pulls events read-only and shows the timeline on the payment.
- SQL suite: no role can insert/update/delete events; every payment change creates exactly one event.

### PSEC-06 · Payment details shown to customers (anti-redirect)
**Size:** M · **Dep:** SET-07 (re-auth flow) · **Refs:** PRD PAY-11, SEC §11.4, FE §12.4
**Acceptance criteria**
- `payment_accounts` table; RPC `set_payment_account` requiring a sign-in within 10 minutes; changes active after 24 h (first setup immediate); cancel needs re-auth too.
- Email notice on change (Supabase Auth email or a function using the free tier); Today banner while pending; `details_changed` event with masked numbers.
- Tests: RPC rejects stale sessions; pending change not served by `public-menu`; cancel works.

## Epic WEB — Customer order page

### WEB-01 · Data model, slugs and settings
**Size:** M · **Dep:** PSEC-04 · **Refs:** PRD WEB-1, WEB-9, ARCH §16.2, SEC §11.7
**Acceptance criteria**
- Migrations: `businesses.public_slug/page_enabled/page_paused_until/page_settings`, `products.is_public`, `order_requests`, `rate_limits`; RLS per ARCH §16.2; anon has no grants (tested).
- Slug rules: format, reserved words, availability check RPC (rate-limited), 30-day hold after change.
- App: Settings → Order page (FE §12.1) with link, QR, product visibility, intro, notice/cutoffs, pause.

### WEB-02 · `public-menu` function
**Size:** M · **Dep:** WEB-01, CAPX-02 · **Refs:** ARCH §16.3, SEC §11.3
**Acceptance criteria**
- Returns only allow-listed fields for an enabled slug; open dates/slots for 30 days computed with the shared capacity rules; cached 60 s; CORS allow-list; identical response for unknown and disabled slugs.
- Deno tests: hidden/inactive products never returned; no payment numbers; paused flag; rate limit.

### WEB-03 · Order page (static web app)
**Size:** L · **Dep:** WEB-02 · **Refs:** PRD WEB-2…5, WEB-8, WEB-10, FE §11
**Acceptance criteria**
- `web/order-page/`: TypeScript, no framework, CSP-compatible (no inline script), < 150 KB first load; menu, item sheet, basket (sessionStorage), your-order parchi, details form, placed screen, paused/not-found; EN/UR with RTL and Nastaliq.
- "Order on WhatsApp instead" builds a pre-filled message from the basket.
- Deployed to Cloudflare Pages from CI on `main`; security headers file (`_headers`) per SEC §11.7.
- Tests: unit tests for basket/pricing display, Playwright (free) smoke test on a mobile viewport in EN and UR.

### WEB-04 · `public-order` intake function
**Size:** L · **Dep:** WEB-02 · **Refs:** PRD WEB-4, WEB-6, ARCH §16.3, SEC §11.3
**Acceptance criteria**
- Pipeline exactly as ARCH §16.3: size guard → schema → Turnstile → rate limits (hashed keys) → slug → product checks → server pricing → capacity/cutoffs → phone normalisation → insert request with hashed status token → response.
- Global circuit breaker and kill switch.
- Deno tests for every rejection in SEC §11.9 and for tampered prices (ignored, recomputed); log test proves no PII.

### WEB-05 · Customer payment screenshot upload
**Size:** M · **Dep:** WEB-04, PSEC-02 · **Refs:** SEC §11.6
**Acceptance criteria**
- `public-proof` issues a single-use 5-minute signed URL for `request-proofs/{business}/{request}/…`; page re-encodes the image via canvas (≤ 1280 px, JPEG) before upload; magic-byte check; 2 MB cap; private bucket.
- The request shows "claimed Rs X" (customer-typed amount, optional) as **unverified**.
- Tests: wrong type, too big, expired URL, second use of URL all rejected.

### WEB-06 · Requests inbox and accept flow (app)
**Size:** L · **Dep:** WEB-04 · **Refs:** PRD WEB-6, FE §12.2, SEC §11.8
**Acceptance criteria**
- Sync pulls `order_requests` (and proofs on open); notification "New order request #12 · 3 items" (no PII).
- Inbox + request review; Accept creates the customer (or matches by phone) and the order through `OrderService` with source `web`, copies the proof into a customer-sourced **unverified** payment, and calls `resolve_order_request`; Decline with reason.
- Duplicate-accept safe (idempotent RPC); accepted requests can't be accepted again from another phone.
- Tests: repository/RPC idempotency, widget tests for accept/decline, E2E scenario added to `test/e2e/` (page request → inbox → accept → Today).

### WEB-07 · Customer status link
**Size:** M · **Dep:** WEB-06 · **Refs:** PRD WEB-7, SEC §11.7
**Acceptance criteria**
- `order-status` function by token hash; returns only the allow-listed fields; expires 30 days after close.
- Status page on the site (FE §11.2 #5).
- Tests: 10,000 random tokens → all not_found; response contains no address/phone; expired token → not_found.

### WEB-08 · Retention and privacy for customers
**Size:** M · **Dep:** WEB-06 · **Refs:** SEC §11.2, §11.6
**Acceptance criteria**
- Daily scheduled purge function (pg_cron or GitHub Actions call) implementing SEC §11.6; tested on seeded data.
- Privacy policy customer section and consent text (EN/UR) (extends REL-02); Data safety rows updated (SEC §9).
- Seller can delete a customer and all their requests from the app.

## Epic CAPX — Capacity and cutoffs

### CAPX-01 · Day capacity on the calendar
**Size:** S · **Dep:** ORD-08 · **Refs:** PRD CAPX-1, FE §12.6
**Acceptance criteria**
- Optional max orders per day (settings); per-day fill computed from product capacities and order counts; calendar fill bar and "Full" stamp; widget + golden tests.

### CAPX-02 · Closed dates, notice and cutoffs (shared rules)
**Size:** M · **Dep:** CAPX-01 · **Refs:** PRD CAPX-2, ARCH §16.5
**Acceptance criteria**
- Settings: closed dates/ranges, minimum notice days, next-day cutoff time, season cutoffs ("Eid orders close on …").
- One rule set implemented in Dart and Deno, verified by shared JSON test vectors (Asia/Karachi, DST-free).
- Manual order form and review warn (don't block) for the seller; the order page never offers closed/full/past slots.

## Epic GROW — Growth tools

### GROW-01 · Menu card image/PDF
**Size:** M · **Dep:** WEB-01 · **Refs:** PRD GROW-1, FE §12.5
**Acceptance criteria**
- Portrait card rendered from catalogue (public products), EN/UR, with QR to the order page; share as PNG or PDF; golden tests both languages.

### GROW-02 · Receipt image
**Size:** S · **Dep:** PSEC-06 · **Refs:** PRD GROW-2
**Acceptance criteria**
- Parchi as an image with active payment details; share then click-to-chat; golden test.

### GROW-03 · Win-back lists
**Size:** M · **Dep:** CUS-02, MSG-02 · **Refs:** PRD GROW-3
**Acceptance criteria**
- Segments: chosen date range (e.g. last Eid), regulars (≥ 3 orders), not seen 60 days; counts; new templates; click-to-chat queue with "Next"; message log entries. Domain tests for segments.

### GROW-04 · Polite balance reminders
**Size:** S · **Dep:** PSEC-04 · **Refs:** PRD GROW-4
**Acceptance criteria**
- Khata action with gentle EN/Roman Urdu/Urdu templates using verified balance only; 3-day throttle per customer from the message log.

## Epic P6QA — Phase 6 security and release gate

### P6QA-01 · Phase 6 security test suite
**Size:** L · **Dep:** WEB-07, PSEC-06 · **Refs:** SEC §11.9
**Acceptance criteria**
- SQL suite extended (anon grants, payment_events immutability, duplicate indexes, request RLS); Deno tests for all public functions; page header/CSP and XSS checks automated in CI.
- Every SEC §11.9 item checked off in `docs/security-review.md` with evidence.

### P6QA-02 · Abuse and load test
**Size:** M · **Dep:** P6QA-01 · **Refs:** SEC §11.3
**Acceptance criteria**
- Scripted test (k6 free or a Deno script) against a staging project: rate limits and circuit breaker trip as configured; `public-menu` served from cache at 50 req/s; results recorded.

### P6QA-03 · External review
**Size:** S · **Dep:** P6QA-01
**Acceptance criteria**
- One independent person spends an afternoon trying to break the page and payment flows; findings logged and fixed or ticketed before the page goes public.

## Epic PLAN — Plans (only if Pally becomes a business)

> On hold: the owner decided (2026-10-24) to stay free for now and approve paid plans later. Don't start until approved.

### PLAN-01 · Entitlements
**Size:** M · **Refs:** PRD PLAN-1, PLAN-2
**Acceptance criteria**
- Server-side `business_plans` (free/paid, limits); limits enforced in functions (page orders/month, AI quota); app shows usage; "Order page by Pally" footer on free.

### PLAN-02 · Manual plan payments
**Size:** M · **Dep:** PLAN-01
**Acceptance criteria**
- Seller pays by JazzCash/Easypaisa/bank and submits the reference in the app; a Pally admin (separate admin role, MFA, audited) confirms; plan extended. Pally never handles customer order money.

---

## Ticket count summary
| Phase | Tickets |
|---|---|
| 1. Foundation | 34 |
| 2. Core loop | 29 |
| 3. Run the day | 23 |
| 4. Polish & launch | 22 |
| 5. v2 | 21 (V2-B's 3 moved into Phase 6) |
| 6. Customer side & trust | 25 |
| **Total** | **151** (the 3 superseded V2-B tickets not counted) |
