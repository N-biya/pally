# Parchi

WhatsApp orders, sorted. An Android (Flutter) app for Pakistani home sellers:
share a WhatsApp order (text or voice note) into Parchi, AI turns it into a
structured order, and the app runs prep, payments, delivery and customer
messages. Local-first, Supabase backend, zero cost.

See [`docs/`](docs/) for the full
specification.

## Layout

| Path | What |
|---|---|
| `app/` | Flutter app (Android only, `minSdk 24`, applicationId `com.parchi.app`) |
| `supabase/` | Migrations and edge functions (`parse-order`, `delete-account`, `keep-alive`) |
| `tools/ai-eval/` | Parsing-accuracy test set and report script |
| `docs/` | PRD, architecture, security, frontend spec, feature tickets |

## Getting started

```bash
cd app
cp env/example.json env/dev.json     # then fill in your Supabase values
flutter pub get
flutter run --dart-define-from-file=env/dev.json
```

### Commands

```bash
cd app && dart run build_runner build --delete-conflicting-outputs   # codegen
cd app && flutter analyze && flutter test                            # checks
cd supabase/functions && deno test                                   # function tests
```

### Backend

This project runs against a hosted Supabase Free project (no local Docker
stack). Migrations are applied with `supabase db push`. The local stack
(`supabase start`) and the RLS test suite in ticket BE-06 need Docker and are
deferred until it is installed.

## Status

Under construction, ticket by ticket — see [`docs/05-FEATURE-TICKETS.md`](docs/05-FEATURE-TICKETS.md).
