# Security review (SEC-02)

The SEC §10 checklist, checked on **2026-10-24** against commit `7a67d06` + SEC-02 fixes, hosted project `vphvigmjdmyzyspewklf`.

**Result:** 10 items pass, 1 passes with a follow-up, and 1 is replaced by a manual check until CI exists. One gap was found and fixed: shared text was not capped at intake.

| # | Check | Result |
|---|---|---|
| 1 | RLS: user A ↛ business B, every table; anon gets nothing | ✅ Pass |
| 2 | Cross-business reference triggers | ✅ Pass |
| 3 | `ai_daily_quota` not client-updatable | ✅ Pass |
| 4 | Storage path isolation; public URLs fail | ✅ Pass |
| 5 | `parse-order` rejects bad requests | ✅ Pass |
| 6 | Prompt injection yields no unsafe output | ✅ Pass |
| 7 | No secrets in the APK | ✅ Pass (recheck release AAB at REL-03) |
| 8 | Logs carry no message text or phones | ✅ Pass |
| 9 | Sign-out wipes DB, key, caches, notifications | ✅ Pass |
| 10 | Account deletion removes rows, storage, auth user | ⚠️ Pass in tests; live run pending |
| 11 | Share-intent fuzzing | ✅ Pass (gap fixed) |
| 12 | gitleaks clean | ⚠️ Manual history scan clean; CI gitleaks runs on first push |

## Evidence

### 1–4. Database and storage
Suite: `supabase/tests/rls_security_test.sql`. It runs in one transaction and rolls back, so it is safe against production.

```bash
supabase db query --linked -f supabase/tests/rls_security_test.sql
# → ALL SECURITY TESTS PASSED   (live project, 2026-10-24)
```

- **RLS (1):** sections 2–4 cover select, insert, update and delete by user B on every tenant table. Section 8 covers the anonymous role.
- **Triggers (2):** section 5 covers cross-business references and `business_id` moves.
- **Quota (3):** section 6, check "A raises own AI quota", must fail. Section 10 covers the atomic quota counter.
- **Storage (4):** section 9 covers `payment-proofs` path isolation and deletes. The bucket is private, and a public URL returns HTTP 400:
  ```bash
  curl -o /dev/null -w "%{http_code}" \
    https://vphvigmjdmyzyspewklf.supabase.co/storage/v1/object/public/payment-proofs/<id>/x.jpg
  # → 400
  ```

### 5. `parse-order` rejections
Deno tests in `supabase/functions/` (`deno test`: 59 pass).

| Case | Test |
|---|---|
| No or bad JWT | `parse-order/handler_test.ts` › "missing or bad JWT is unauthorized" |
| Oversized body | › "oversized bodies are 413" |
| Bad MIME | › "audio: MIME allow-list and duration estimate" |
| User without business | › "a user without a business is no_business" |
| Over quota | `_shared/quota_test.ts` › "allows up to the quota, then quota_exceeded" |
| Malformed input | › "bad payloads are invalid_input and never parsed" |

### 6. Prompt injection
`tools/ai-eval/cases.jsonl` has 10 injection cases, `i01`–`i10`. They cover ignore-instructions, fence break, JSON smuggling, exfiltration, "price 0", fake product ids and Roman-Urdu variants.

The baseline (`tools/ai-eval/reports/baseline.md`) gets 8 of 10 fully correct. The two misses are ordinary parsing errors, not followed instructions:
- `i05`: quantity 1 instead of 2.
- `i09`: wrong delivery date.

Server-side validation also bounds whatever the model returns:
- `_shared/ai/validate_test.ts` › "unknown fields are dropped (also nested)"
- › "foreign ids are nulled; variant must belong to product"
- › "quantities are clamped and rounded"

Prices never come from the model: line prices come from the catalog. Every result goes through seller review before anything is saved.

### 7. No secrets in the APK
`apktool` isn't installed (it needs a download), so the APK was unzipped and grepped instead:

```bash
unzip app-debug.apk -d apk && grep -rla 'service_role' apk   # 1 hit, see below
grep -rlaE 'AIza[0-9A-Za-z_-]{35}' apk                        # 0
grep -rlaE 'gsk_[0-9A-Za-z]{20,}' apk                         # 0
```

- The single `service_role` hit is a doc comment from the `supabase` package source inside the debug `kernel_blob.bin`. Release builds are AOT-compiled and carry no source.
- The only embedded JWT is `SUPABASE_ANON_KEY`, and its decoded `role` claim is `anon`.

**Follow-up (REL-03):** repeat this grep on the signed release AAB.

### 8. Logs
- **Functions:** an allow-list logger drops content fields.
  - `_shared/shared_test.ts` › "logger drops anything not allow-listed"
  - `parse-order/handler_test.ts` › "logs carry metadata only"
  - `delete-account/handler_test.ts` › "logs carry no user id or content"
- **App:**
  - `test/security/release_hardening_test.dart` › "no print/debugPrint in app code outside devLog". `devLog` is debug-only.
  - Release logcat `d/v/i` calls are stripped by R8 (`proguard-rules.pro`).
  - Supabase clients run with `debug: false`.

### 9. Sign-out wipe
`test/features/auth/sign_out_test.dart`:
- "wipes everything, then ends the session last": DB and key, notifications, capture files, image cache, PKCE.
- "a failing cleanup step does not stop the wipe or sign-out"

### 10. Account deletion
- `supabase/functions/delete-account/handler_test.ts` (6 tests) covers:
  - order: storage → businesses (cascade) → auth user
  - rejects no or bad JWT
  - requires a sign-in within 10 minutes
  - idempotent retry after a partial failure
- `app/test/features/settings/account_deletion_test.dart` covers:
  - re-auth paths (Google and password)
  - wipe after 200, or after 401 meaning the account was already deleted
  - no wipe on failure
- Deployed. An unauthenticated POST returns 401.

**Follow-up:** one live end-to-end deletion with a throwaway account. Then confirm with `select count(*)` that its business rows are gone, the `payment-proofs/<id>/` prefix is empty, and the user is missing from Authentication → Users.

### 11. Share-intent fuzzing
- **Gap found and fixed:** shared text had no size cap at intake; only the 4,000-char AI input was truncated. `MainActivity.readShare` and `parsePayload` now keep at most 20 texts of 20,000 chars each.
- `test/features/capture/share_intake_test.dart` › "fuzz: huge, binary-looking and malformed shares stay bounded" covers:
  - 5 MB text
  - 50 texts
  - control characters
  - a missing path or URI
  - an unsupported MIME
  - non-map and non-list garbage
- Files go through a Kotlin MIME allow-list (audio and images only), size limits (5 MB audio, 15 MB images), a 3-minute audio limit, and random file names. Covered by "too long / too big audio is rejected and deleted" and "platform maps are decoded defensively".

### 12. Secrets in git
gitleaks isn't installed (it needs a download), so all 108 commits were scanned instead:

```bash
git log -p --all | grep -cE 'AIza[0-9A-Za-z_-]{35}'                         # 0
git log -p --all | grep -cE 'gsk_[0-9A-Za-z]{20,}'                           # 0
git log -p --all | grep -E '^\+.*eyJ…\.eyJ…\.'                               # 0
git log -p --all | grep -ciE 'PRIVATE KEY|sb_secret_|SUPABASE_DB_PASSWORD=…' # 0
```

`.gitignore` covers `app/env/*.json` (except `example.json`), `supabase/.env`, `supabase/functions/.env`, `*.jks`, `*.keystore`, `key.properties` and `app.*.symbols`.

**Follow-up:** `ci.yml` already has a `secrets` job (`gitleaks/gitleaks-action@v2`). It will run on the first push once the repo is on GitHub.

## Open items
1. Run a live account-deletion end-to-end with a throwaway account (item 10).
2. Grep the signed release AAB for secrets (item 7, REL-03).
3. Push the repo to GitHub so the CI gitleaks job runs (item 12).
4. Rotate the Gemini API key: it was pasted into a chat on 2026-10-19.
