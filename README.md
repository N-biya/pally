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

### Backend (no Docker on dev machines)

Development and production use a hosted Supabase Free project (region:
Mumbai, `ap-south-1`). The Supabase CLI lives outside the repo:

```powershell
$sb = 'E:\tools\supabase-cli\node_modules\.bin\supabase.cmd'
& $sb login                                   # once; opens the browser
& $sb link --project-ref <project-ref>        # once; asks for the DB password
& $sb db push                                 # apply supabase/migrations
& $sb db query --linked -f supabase/tests/rls_security_test.sql   # security suite (rolls back)
& $sb functions deploy keep-alive --no-verify-jwt
```

App config: put the project URL and anon key in `app/env/dev.json` /
`app/env/prod.json` (git-ignored). Never commit the service-role key or DB
password.

CI runs a local Supabase stack in Docker on the GitHub runner only and
executes the same security suite (`.github/workflows/ci.yml`, job
`database`). The `keep-alive` workflow needs the repo secret `SUPABASE_URL`.

## Status

Under construction, ticket by ticket — see [`docs/05-FEATURE-TICKETS.md`](docs/05-FEATURE-TICKETS.md).
