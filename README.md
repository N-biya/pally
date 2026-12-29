# Pally

<img src="app/assets/brand/pally_logo.png" alt="Pally logo" width="96" align="right">

**WhatsApp orders, sorted.** An Android app for Pakistani home sellers (bakers, caterers, boutiques, crafters). The seller shares a WhatsApp order — text or a voice note — into Pally, AI turns it into a structured order for the seller to review, and the app then runs the rest of the order's life: prep list, payments, delivery list and customer messages. English and Urdu (RTL, Nastaliq), local-first, works offline, runs on free tiers.

The project's code name is *Parchi* (پرچی, the paper slip an order is written on), so the package, folders and docs say `parchi`; the app is called **Pally**.

## What it does

| Area | Highlights |
|---|---|
| **Capture** | Share a WhatsApp text, voice note or payment screenshot into the app; paste; record a voice order. Phone numbers are redacted on the phone before anything reaches the AI. |
| **AI reading** | An edge function asks Gemini (falling back to Groq) for a strict JSON order; the server validates it against the catalogue. The seller always reviews it before it is saved. |
| **Orders** | Today, list, calendar and detail screens; status stamps; capacity warnings; duplicate an order. |
| **Payments** | Cash, JazzCash, Easypaisa, bank transfer; screenshot OCR on the phone; balances and customer khata. |
| **Run the day** | Prep list (what to make, by time slot), delivery list and rider list, shareable as images. |
| **Messages and reminders** | Click-to-chat WhatsApp templates in English, Roman Urdu and Urdu; local reminders and daily summaries. |
| **Insights and settings** | Revenue, best sellers, busiest days; themes with custom colours; app lock; CSV export; account deletion. |

## Architecture

```
 Android app (Flutter)                           Supabase (free tier)
 ┌───────────────────────────────┐   HTTPS      ┌─────────────────────────────┐
 │ UI (Riverpod, go_router)      │  ─────────►  │ Edge functions (Deno)       │
 │ Repositories ─► Drift (SQLCipher) │  JWT     │  parse-order ─► Gemini/Groq │
 │      │  outbox (one transaction)  │          │  delete-account, keep-alive │
 │      ▼                        │  ◄───────►   │ Postgres + RLS on every table│
 │ Sync engine (push outbox,     │   sync       │ Storage (private bucket)    │
 │   pull by server_updated_at)  │              │ Auth (Google, email)        │
 │ On-device OCR (ML Kit)        │              └─────────────────────────────┘
 └───────────────────────────────┘
```

- **Local-first.** Every read and write goes to an encrypted Drift (SQLite/SQLCipher) database on the phone; a repository writes the row and its outbox entry in one transaction; the sync engine pushes and pulls when online (last-write-wins per row). Everything except AI reading works offline.
- **Money** is integer paisa in Dart and Drift, `numeric(10,2)` on the server, converted only at the sync boundary.
- **Tenancy and security.** Every table is scoped to a business with row-level security; edge functions derive the business from the JWT and never trust a `business_id` from the client. AI keys live only in Supabase secrets. No message text, phone numbers or addresses are ever logged.
- **Design.** "Kitchen Ledger": paper, ink and one stamp colour; orders are drawn as paper slips (*parchis*); receipt-style monospace numbers.

Details: [`docs/02-TECHNICAL-ARCHITECTURE.md`](docs/02-TECHNICAL-ARCHITECTURE.md) and [`docs/03-SECURITY-AND-ACCESS.md`](docs/03-SECURITY-AND-ACCESS.md).

## Repository layout

| Path | What |
|---|---|
| `app/` | Flutter app (Android only, `minSdk 24`, applicationId `com.parchi.app`) |
| `app/lib/core/` | Theme, widgets, database, sync, routing, localisation, security |
| `app/lib/features/` | One folder per feature (`capture`, `orders`, `payments`, `prep`, …) |
| `app/test/` | Unit, widget, golden (`--tags golden`) and end-to-end (`test/e2e/`) tests |
| `app/integration_test/` | The end-to-end scenarios and the DB encryption check on a real phone |
| `supabase/` | Migrations, edge functions, and the RLS/storage security suite |
| `tools/ai-eval/` | AI parsing test set (Roman Urdu/Urdu/English) and accuracy report |
| `tools/make_icons.py` | Builds launcher, notification and splash icons from the logo |
| `tools/build_release.ps1` | Obfuscated release APK/AAB |
| `docs/` | PRD, architecture, security, frontend spec, feature tickets, security review, backup/restore |

## Getting started

```bash
cd app
cp env/example.json env/dev.json     # then fill in your Supabase URL and anon key
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run --dart-define-from-file=env/dev.json
```

Install builds on a phone with `adb install -r` (keeps the app's data); `flutter install` uninstalls first and wipes it.

### Checks

```bash
cd app && flutter analyze && dart format --set-exit-if-changed lib test integration_test
cd app && flutter test --exclude-tags golden          # unit, widget, e2e
cd app && flutter test --tags golden                  # goldens (Windows-rendered)
cd supabase/functions && deno test                    # edge functions
powershell -File tools/build_release.ps1 [-Aab]       # obfuscated release build
```

### Backend (no Docker on dev machines)

Development uses a hosted Supabase Free project (region Mumbai, `ap-south-1`). The Supabase CLI lives outside the repo:

```powershell
$sb = 'E:\tools\supabase-cli\node_modules\.bin\supabase.cmd'
& $sb login                                   # once; opens the browser
& $sb link --project-ref <project-ref>        # once; asks for the DB password
& $sb db push                                 # apply supabase/migrations
& $sb db query --linked -f supabase/tests/rls_security_test.sql   # security suite (rolls back)
& $sb functions deploy parse-order --use-api
& $sb functions deploy delete-account --use-api
& $sb functions deploy keep-alive --use-api --no-verify-jwt
& $sb secrets set GEMINI_API_KEY=... GROQ_API_KEY=...
```

Never commit the service-role key, DB password or API keys; `app/env/*.json` (except `example.json`) is git-ignored.

CI (`.github/workflows/`) runs analyze, format, tests, function tests, the security suite on a throwaway Supabase stack, and gitleaks; `keep-alive.yml` stops the free project pausing; `purge-requests.yml` removes old order-page requests daily; `backup.yml` makes an encrypted backup when run by hand ([`docs/backup-restore.md`](docs/backup-restore.md)).

## Status

Phases 1–4 are built (see [`docs/05-FEATURE-TICKETS.md`](docs/05-FEATURE-TICKETS.md)); the remaining release steps (beta with real sellers, Play Store listing) need the owner. The customer order page (menu, basket, order requests and status) is built too; its code is in `web/order-page/` and `supabase/functions/`.
