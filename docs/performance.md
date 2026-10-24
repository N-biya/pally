# Performance pass (QA-03)

Targets (PRD §8): cold start < 2.5 s on a mid-range phone; order list scrolls with no frames over 16 ms; parse result < 6 s (text) / < 15 s (1-min voice).

## Database with 2,000 orders (host, 2026-10-24)

`app/test/perf/db_perf_test.dart` seeds 2,000 orders (4,000 items, 1,000 payments, 300 customers) in an in-memory Drift database and times the work behind the main screens. It runs with every `flutter test` and fails if a budget is exceeded, so an accidental N+1 query or full scan shows up in CI.

| Work | Time (dev PC, JIT) | Budget |
|---|---|---|
| Orders feed: load 4 tables + join (first run, includes VM warm-up) | 554–629 ms | 2,000 ms |
| — orders table, warm | 80 ms | |
| — order_items table, warm | 101 ms | |
| — payments table, warm | 23 ms | |
| — customers table, warm | 10 ms | |
| Join 2,000 orders in memory | 1 ms | 300 ms |
| Insights for 90 days (SQL aggregates) | 49–126 ms | 1,000 ms |
| Prep list aggregation over 2,000 orders | 23 ms | 300 ms |

**Reading:** the steady cost of the orders feed is ~215 ms on a PC — row mapping, not queries (no N+1, indexes used). A mid-range phone in release (AOT) is typically 2–4× slower, so ~0.5–0.9 s for 2,000 orders: inside the cold-start budget, but it is the largest single cost.

**Fix if the phone numbers come in high:** the feed loads every order (ORD-03 design). Limit the startup query to a window (e.g. 60 days back, all future) and page older history on demand. Not done yet — measure first.

## To measure on the phone (owner)

Use a profile build on the Redmi with seeded data:

```bash
cd app
flutter run --profile --dart-define-from-file=env/dev.json -d 99e41457
```

1. **Cold start:** force-stop the app, then `adb shell am start -W -n com.parchi.app/.MainActivity` — record `TotalTime` (three runs, take the median). Target < 2,500 ms.
2. **Scrolling:** in the profile run, open DevTools → Performance, scroll Orders → All for 10 s, note the worst frame and jank count. Target: no frames over 16 ms in typical scrolling.
3. **Parse time:** share a typical text order and a 1-minute voice note; note time to the review screen.

| Measurement | Result | Date |
|---|---|---|
| Cold start (median of 3) | — | — |
| Worst frame while scrolling Orders | — | — |
| Text parse | — | — |
| 1-min voice parse | — | — |
