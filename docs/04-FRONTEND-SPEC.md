# Parchi — Frontend Specification

Read with: `01-PRD.md` (requirement IDs referenced here), `02-TECHNICAL-ARCHITECTURE.md` (theming engine, routes).

---

## 1. Design direction: "Kitchen Ledger"

Parchi should feel like a **well-kept order book on a bakery counter**: warm paper, chocolate-brown ink, a red rubber stamp, receipt slips. Crafted and tactile, but calm and fast to use with flour on your hands.

**One-line test:** if a screen could belong to any other app with a different logo, it's not done.

### Principles
1. **The order is a parchi.** Orders are rendered as paper slips (tickets), not generic cards. This is the signature element; use it consistently and nowhere decorative.
2. **Ink, paper, stamp.** Three roles for colour: *paper* (backgrounds), *ink* (text, primary actions), *stamp* (status and the one most important action per screen). Stamp colour is used sparingly — if everything is red, nothing is.
3. **Numbers are first-class.** Money, quantities, times, and order numbers use a monospaced receipt face with tabular figures, so columns line up like a till receipt.
4. **Calm by default, loud when it matters.** Unpaid balances, AI-uncertain fields, and overdue orders are the only things allowed to shout.
5. **Thumb-first.** Primary actions in the bottom 40% of the screen. One-handed use while cooking.
6. **Urdu is not a translation afterthought.** Every layout is designed and tested in RTL with Nastaliq line heights.

### Anti-generic rules (do not do these)
- ❌ Purple/blue gradients, glassmorphism, neon glows, "AI sparkle" icons everywhere.
- ❌ Default Inter/Roboto everywhere; default Material icons.
- ❌ Three identical rounded stat cards at the top of every screen.
- ❌ Heavy drop shadows on every card. Use paper tone + hairline borders; shadow only for things that float (sheets, FAB, snackbars).
- ❌ Emoji as icons. Stock 3D illustrations. Lottie confetti.
- ❌ Centered-everything layouts with giant empty hero areas.
- ❌ Pure black (#000) dark mode or pure white (#FFF) light backgrounds.
- ✅ Instead: paper textures (very subtle), perforated slip edges, stamp chips, monospace numbers, hand-drawn line illustrations, editorial serif headlines.

## 2. Design tokens

All tokens live in `core/theme/` as a `ThemeExtension<AppTokens>` plus a Material `ColorScheme` mapped from them. **Widgets never use raw hex values or `Colors.*`.**

### 2.1 Colour — default preset "Chocolate Cherry"

| Token | Role | Light | Dark |
|---|---|---|---|
| `paper` | App background | `#FBF6EF` | `#17110E` |
| `paperRaised` | Cards, slips | `#FFFDF9` | `#211814` |
| `paperSunken` | Inputs, grouped areas, list headers | `#F3EAE0` | `#2C211C` |
| `ink` | Primary text, primary buttons | `#2B1A14` | `#F3E9DF` |
| `inkMuted` | Secondary text | `#6E5A50` | `#BFAEA2` |
| `inkFaint` | Placeholder, disabled (never text that must be read) | `#98837A` | `#7D6C63` |
| `rule` | Hairline borders, dividers, perforations | `#E3D5C6` | `#3E2F28` |
| `brand` (chocolate) | Brand surfaces, app bar accents, selected nav | `#4A2C21` | `#E8C4A8` |
| `onBrand` | Text on brand | `#FFF8F1` | `#2B1A14` |
| `stamp` (cherry) | FAB, key CTA, status stamps, unpaid | `#C2412D` | `#FF7A66` |
| `onStamp` | Text on stamp | `#FFFFFF` | `#2B1A14` |
| `success` | Paid, delivered | `#2F6B3A` | `#8FCB97` |
| `successSoft` | Paid chip background | `#E3F0E2` | `#1F3323` |
| `warning` | Due soon, capacity warnings | `#8A5A00` | `#F3C969` |
| `highlight` | AI-uncertain field background | `#FCEBB6` | `#4A3B12` |
| `onHighlight` | Text on highlight | `#5C4300` | `#FCEBB6` |
| `danger` | Errors, destructive actions | `#8E1B1B` | `#FF9C8F` |
| `dangerSoft` | Error backgrounds | `#F7E1DD` | `#3D1A16` |
| `info` | Neutral info, pickup tag | `#2E5E7A` | `#9CC6E0` |

Rules:
- `stamp` and `danger` are both reds; **danger is always paired with an icon and text**, never colour alone. `stamp` is never used for errors.
- All text/background pairs above meet WCAG AA (4.5:1 for body, 3:1 for ≥ 18 sp bold). `inkFaint` is held to 3:1 on every paper tone (placeholders/disabled only; light value darkened from `#A4928A` in every preset to reach it). A unit test asserts this for every preset (ticket DS-04); the pair list lives in `core/theme/contrast.dart`.

### 2.2 Theme presets (Settings → Appearance)
Each preset defines the full token table for light and dark (`core/theme/presets.dart`, generated and AA-checked). In **light** mode the *main colour* is a pastel (`brandSoft`) that also tints the paper, so the whole background carries it; `brand` is a deeper shade of the same hue for text and icons, and `stamp` is a deep highlight for stamps and due amounts. **Dark** mode uses the same names and hues on dark paper. Semantic colours (success, warning, highlight, danger, info) are shared. Selected states (segmented buttons, chips) use `brandSoft` with `ink` on top.

| Preset | Main (light, `brandSoft`) | Paper (light) | `brand` | Highlight (`stamp`) |
|---|---|---|---|---|
| **Peach Cream** (default) | `#F8CBAA` | `#FDEEE3` | `#9A5A2D` | `#BD430F` |
| **Blush Pink** | `#F4AFC0` | `#FBE4EA` | `#9E2E4A` | `#C41C54` |
| **Mint Green** | `#BCE6D1` | `#E9F7F0` | `#2E7A54` | `#127D56` |
| **Lavender Mist** | `#C9B8EA` | `#EDE7F8` | `#532E9E` | `#6E2EB8` |
| **Sky Blue** | `#B3D4EF` | `#E6F1FA` | `#2E6C9E` | `#2E57B8` |
| **Butter Yellow** | `#FAE7A8` | `#FDF7E2` | `#826D26` | `#A95C04` |
| **Lilac Dream** | `#E3BFE0` | `#F6EAF5` | `#8F3D88` | `#B2348C` |
| **Coral Sunset** | `#F8B7AA` | `#FDE7E3` | `#9E412E` | `#C9221D` |
| **Custom** | user-picked | tinted from main | derived | user-picked |

### 2.3 Custom colours
- Settings → Appearance → Custom: pick **Main colour** (pastel `brandSoft`; also tints the paper) and **Highlight colour** (stamp) from a curated grid of 24 pastels, or a full HSV picker behind "More colours".
- Engine (see architecture §10): derive tonal palettes (HCT) → map to tokens for light and dark → **auto-correct contrast** (shift tone until AA passes) → show a live preview of a parchi, a button, and a status stamp before saving.
- If correction changed the colour noticeably, show a small note: "Adjusted slightly so text stays readable."
- "Reset to default" always available.

### 2.4 Typography

| Role | Font | Notes |
|---|---|---|
| Display / headlines | **Fraunces** (variable, OFL) | Soft serif with character. Use optical size axis; `SOFT` 50, `WONK` 0 for UI headings. |
| Body / UI | **Instrument Sans** (OFL) | Clean, slightly condensed, not the default AI-app look. |
| Numbers, money, order no., times | **IBM Plex Mono** (OFL) | Receipt feel; tabular figures. |
| Urdu (all roles) | **Noto Nastaliq Urdu** (OFL) | Increased line height; never mono for Urdu text. |

Bundle fonts in `assets/fonts/` (no runtime fetching — offline). Load the Urdu font only when locale is `ur` if size is a concern.

**Type scale (English; sp)**

| Token | Font | Size / line height | Weight | Use |
|---|---|---|---|---|
| `displayL` | Fraunces | 34 / 40 | 600 | Onboarding, empty-state headlines |
| `titleL` | Fraunces | 26 / 32 | 600 | Screen titles ("Today") |
| `titleM` | Fraunces | 20 / 26 | 600 | Section headings, sheet titles |
| `bodyL` | Instrument Sans | 16 / 24 | 400 | Main text |
| `bodyM` | Instrument Sans | 14 / 20 | 400 | Secondary text |
| `label` | Instrument Sans | 14 / 18 | 600 | Buttons, chips, tabs |
| `caption` | Instrument Sans | 12 / 16 | 500 | Metadata |
| `numL` | Plex Mono | 24 / 28 | 600 | Totals, dashboard figures |
| `numM` | Plex Mono | 16 / 22 | 500 | Prices, quantities in lists |
| `numS` | Plex Mono | 13 / 18 | 500 | Order numbers, times |
| `stamp` | Instrument Sans | 11 / 14 | 700, letter-spacing 0.8, UPPERCASE | Status stamps (English) |

**Urdu adjustments:** same sizes +1 sp for body roles; line height ×1.6 (Nastaliq needs vertical room); stamps not uppercased (no case in Urdu); headlines use Nastaliq 600 rather than Fraunces. Numbers stay in Plex Mono with Western digits.

### 2.5 Spacing, radius, elevation
- Spacing scale (4-pt): `4, 8, 12, 16, 20, 24, 32, 40, 56`. Screen side padding **16**. Between slips **12**.
- Radius: slips **14**, inputs **12**, buttons **12**, chips **8**, bottom sheets **24** (top only), FAB **18** (squircle-ish, not a circle).
- Elevation: none for slips (border `rule` 1 px). `level1` soft shadow (y 2, blur 8, ink @ 8%) only for bottom sheets, FAB, snackbars, sticky footers.
- Paper texture: optional 2% opacity noise PNG tiled on `paper`; disabled in dark mode and when "Reduce motion/effects" is on.

### 2.6 Iconography
- **Phosphor Icons** (`phosphor_flutter`), *Regular* weight for UI, *Duotone* only in empty states and onboarding.
- Size 20 in lists, 24 in nav/app bar.
- Directional icons (arrows, chevrons, send) mirror in RTL; non-directional (clock, cake) do not.

### 2.6a Logo and app icon (REL-01)
- The Pally logo (coral P with a striped awning, a smile and a sparkle; owner-supplied) lives in `app/assets/brand/`. `pally_logo_source.jpg` is the master; `tools/make_icons.py` builds the in-app `pally_logo.png`, launcher icons (legacy, adaptive with the logo's cream `#FEF7E7` background, Android 13 monochrome), the notification icon, splash images and the 512 px Play Store icon. Re-run it after any logo change.
- The logo is always full colour (never theme-tinted) and appears on the splash and sign-in screens via `AppLogo`. Splash: cream in light mode, dark `paper` in dark mode.

### 2.7 Illustrations
- **Status (REL-04, 2026-10-24):** the 14 files in `app/assets/illustrations/` are interim line art drawn to this spec (consistent strokes, ground line, one accent). The owner will supply final drawings later: replace the SVG files keeping the names, the 120×96 viewBox, `#0000FF` for brand strokes and `#FF0000` for the single accent (see `TokenColorMapper`), then run `./tool/dev.ps1 goldens`.
- Small **hand-drawn line illustrations** (single-weight 2 px strokes, `brand` colour, one `stamp` accent) for empty states and onboarding: a rolling pin, a stack of parchis on a spike, a delivery bike, a cash box, a wilting phone signal (offline).
- Provided as SVG in `assets/illustrations/` (120×96 artboard), drawn with placeholder colours `#0000FF` (strokes → `brand`) and `#FF0000` (the one accent → `stamp`); `AppIllustration` swaps them via a flutter_svg `ColorMapper`, so art follows custom themes. Final art must keep the same two placeholder colours.
- Commission or draw them; placeholder simple line SVGs are acceptable for alpha but must be replaced before the portfolio release.

### 2.8 Motion
| Moment | Animation | Duration |
|---|---|---|
| Status change | Stamp "press": scale 1.25 → 1.0, rotate −8° → −3°, slight ink-spread opacity 0.6 → 1 + light haptic | 220 ms, `easeOutBack` |
| New order saved | Slip slides in from bottom of list with a 2% overshoot | 280 ms |
| AI parsing | Skeleton slip with a horizontal "pen writing" shimmer line, plus rotating friendly lines ("Reading the order…", "Checking your menu…") | loop |
| Uncertain field appears | Highlight fades in 150 ms after the value | 150 ms |
| Bottom sheets | Standard Material spring | — |
| Prep checklist tick | Strike-through draws left→right (RTL: right→left) | 180 ms |

Respect `MediaQuery.disableAnimations` and an in-app "Reduce motion" setting: replace with simple fades ≤ 100 ms.

## 3. Signature components (`core/widgets/`)

### 3.1 `ParchiSlip` (order card)
```
┌────────────────────────────────────────┐  ← top edge: subtle perforation (dotted, `rule`)
│ #1024            Sat 18 Oct · 4–6 pm   │  ← numS (mono)
│ Ayesha Khan                  [CONFIRMED]│  ← titleM-ish (Fraunces 18) + StatusStamp rotated −3°
│ 1 × Chocolate cake (2 lb)              │
│ 12 × Cupcakes                    +1 more│  ← bodyM, max 2 lines of items
│ ┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄ │  ← dashed rule
│ ⌂ DHA Phase 5          Rs 4,800 · Due 2,800│ ← delivery/pickup icon, numM; due in `stamp`
└────────────────────────────────────────┘
```
- Variants: `compact` (lists), `full` (order detail header), `receipt` (shareable image — includes business name, perforation top and bottom, "Thank you" footer).
- Left edge strip 4 px in status colour **only** for overdue orders (past window and not delivered) using `danger`.
- Tap → order detail. Long-press → quick actions sheet (change status, record payment, message customer).
- Swipe right (LTR) / left (RTL) → advance status one step, with undo snackbar.
- Semantics label: "Order 1024, Ayesha Khan, Saturday 18 October 4 to 6 pm, confirmed, total 4,800 rupees, 2,800 due".
- Implementation notes: in Urdu the date row uses the body (Nastaliq) font, since Plex Mono has no Urdu glyphs; swipe-to-advance and the quick-actions sheet are built with the orders feature (ORD tickets). Golden tests are tagged `golden` and run locally only (pixels differ between Windows and the Linux CI).

### 3.2 `StatusStamp`
Rubber-stamp chip: 1.5 px border in stamp colour, text in same colour, transparent fill, rotated −3°, slightly irregular corners (custom `ShapeBorder` with 1 px jitter baked in, not random per frame).

| Status | Colour token | Label EN | Label UR |
|---|---|---|---|
| new | `info` | NEW | نیا |
| confirmed | `brand` | CONFIRMED | کنفرم |
| preparing | `warning` | PREPARING | تیاری |
| ready | `success` | READY | تیار |
| out_for_delivery | `info` | ON THE WAY | راستے میں |
| delivered | `success` (filled `successSoft`) | DELIVERED | پہنچ گیا |
| cancelled | `inkMuted`, strikethrough | CANCELLED | منسوخ |

Payment status uses a separate small `PaymentTag` (not a stamp): Unpaid (`stamp`), Partial (`warning`), Paid (`success`), Overpaid (`info`).

### 3.3 `MoneyText`
Formats integer paisa → `Rs 3,200` (no decimals unless non-zero). Plex Mono, tabular figures. `tone`: neutral / due (stamp) / paid (success). In RTL, wrapped in LTR isolation so "Rs 3,200" never reorders.

### 3.4 `AiField` (review screen)
Text field wrapper that shows confidence:
- **high:** normal field.
- **medium:** `highlight` background, small "Check" label with Phosphor `Eye` icon.
- **low / missing:** `highlight` background + dashed `warning` border + label "Not sure" or "Missing".
- Tapping the info icon shows the **source snippet** from the original message that produced the value (e.g. "…Saturday ko chahiye…").
- When the user edits the field, highlight clears (they've confirmed it).

### 3.5 `DayStrip`
Horizontal scroll of the next 14 days: weekday (caption), date number (numM), and a dot count of orders under each. Selected day = `brand` filled pill. "Today" and "Tomorrow" labels instead of weekday for those days. Long-press opens a month calendar sheet.

### 3.6 `CaptureSheet`
Opened by the FAB. Three large options, each a horizontal row with a line illustration:
1. **Paste message** — opens paste screen; auto-pastes from clipboard if it contains text (with Android 13 clipboard toast awareness).
2. **Record voice order** — records in the app (mic permission asked on first use; timer, level meter, Done / Cancel, stops at 3 min; Opus/OGG on Android 10+, AAC before), then review like a shared voice note. "Choose a voice note file instead" opens the audio file picker.
3. **Write it myself** — manual order form.
Plus a tip at the bottom: "Fastest: in WhatsApp, long-press the message → Share → Parchi" with a 3-frame mini illustration.

### 3.7 Other shared components
- `ParchiButton`: primary (ink fill), stamp (stamp fill, max one per screen), secondary (outlined `rule`), text, danger (`danger` fill, destructive confirmations only). Height 52, radius 12, label `label` style. Loading state keeps width.
- `ParchiInput`: filled `paperSunken`, no underline, 12 radius, label above field (not floating — clearer in Urdu).
- `SectionHeader`: Fraunces `titleM` + optional trailing action.
- `EmptyState`: illustration + Fraunces headline + one sentence + one action.
- `OfflineBanner`: thin bar under the app bar, `paperSunken` with wilting-signal icon: "Offline — everything still works. We'll sync later."
- `SyncDot`: tiny indicator in the app bar (synced / syncing / pending N / error).
- `QuantityStepper`: − [mono number] +, long-press to repeat, supports decimals for kg.
- `WhatsAppButton`: outlined, WhatsApp-green icon only (not a green fill), label "Send on WhatsApp". Icon is `#128C7E` in light mode (`#25D366` is too faint on paper) and `#25D366` in dark; see `core/theme/brand_colors.dart`.
- `ConfirmDestructiveSheet`: for deletes; destructive button in `danger`, requires second tap.

## 4. Navigation

### Bottom navigation (4 tabs + center FAB)
| Tab | Icon (Phosphor) | Route |
|---|---|---|
| Today | `SunHorizon` | `/today` |
| Orders | `Receipt` | `/orders` |
| **[ + New ]** FAB (stamp colour, squircle, notched into the bar) | `Plus` | opens `CaptureSheet` |
| Customers | `UsersThree` | `/customers` |
| More | `DotsThreeCircle` | `/more` (Catalog, Insights, Templates, Settings) |

### Route map
```
/splash
/auth/sign-in
/auth/sign-up
/auth/verify-email
/auth/reset
/onboarding/business → /onboarding/products → /onboarding/look → /onboarding/ai-privacy
/today
/today/prep/:date
/today/delivery/:date
/requests                       (Phase 6: order requests inbox)
/requests/:id
/settings/order-page            (Phase 6)
/settings/payment-details       (Phase 6)
/customers/win-back             (Phase 6)
/orders                         (list with view switcher)
/orders/calendar
/orders/:id
/orders/:id/edit
/orders/new                     (manual)
/capture/paste
/capture/review/:draftId
/capture/queue                  (drafts waiting / failed)
/payments/new?orderId=          (+ ?draftImage=)
/payments/:id
/customers
/customers/:id
/customers/:id/edit
/catalog
/catalog/:productId
/insights
/templates
/templates/:id
/settings
/settings/appearance
/settings/language
/settings/reminders
/settings/whatsapp
/settings/privacy
/settings/security
/settings/sync
/settings/export
/settings/account
```

## 5. Screens

For each screen: purpose, layout, states, and PRD IDs. All screens support light/dark, EN/UR, and text scale up to 200%.

### 5.1 Splash
Paper background, Parchi wordmark (Fraunces, brand colour) with a small stamp icon that "presses" once. Decides route: signed out → sign-in; no business → onboarding; else `/today` (or pending share → capture). Max 1.5 s.

### 5.2 Sign in / Sign up (ACC-1)
- Top: illustration of a stack of slips on a spike; headline "Your orders, all in one place." (Fraunces `displayL`).
- "Continue with Google" (secondary button with Google logo per Google branding rules).
- Divider "or".
- Email + password fields, "Sign in" (ink primary). Links: "Create account", "Forgot password?".
- Language toggle (EN | اردو) at top-right so Urdu users can switch before signing in.
- Errors inline under fields; network errors as snackbar with retry.
- Verify-email screen: envelope illustration, "Open email app" button, "Resend" with 60 s cooldown.

### 5.3 Onboarding (ACC-2…4, SET-10)
Four steps with a slim progress bar of 4 "slip" segments.
1. **Your business** — business name, type (5 large selectable tiles with illustrations: Bakery, Food & catering, Clothing, Crafts & gifts, Other), your name, WhatsApp number (+92 prefix).
2. **What do you sell?** — type-specific suggestions as tappable chips ("Chocolate cake", "Cupcakes (dozen)", "Biryani (per deg)", "Lawn suit 3-pc"); tapping adds with editable price. "Skip for now".
3. **Make it yours** — language, light/dark/system, preset swatches with live mini preview of a parchi.
4. **How AI reading works** — short, honest explanation (see security doc §6), toggle "Use AI to read orders" (on), "Got it" button.
End: celebratory but calm — a single stamp "READY" presses onto a blank slip; button "Go to Today".

### 5.4 Today (home) (ORD-4, PRP, DLV, REM)
```
[app bar]  Parchi            (SyncDot) (search)
Good morning, Sana                       ← Fraunces titleL, greeting by time
Saturday, 18 October                     ← bodyM inkMuted

┌ Today at a glance (one row, not 3 cards) ───────────────┐
│ 6 orders   ·   2 deliveries before 1 pm   ·   Rs 4,500 to collect │  ← numM inline sentence
└────────────────────────────────────────────────────────┘

[ Prep list → ]   [ Delivery list → ]     ← two wide secondary buttons, side by side

Needs attention                           ← SectionHeader, only if any:
  • 2 orders waiting for review (drafts)  → /capture/queue
  • 1 order overdue
  • 3 tomorrow not confirmed

Morning (9–12)                            ← grouped by time window
  ParchiSlip …
Afternoon (12–5)
  ParchiSlip …
Pickup
  ParchiSlip …
```
- `DayStrip` collapses into the app bar on scroll to switch days (Today is default).
- Empty day: illustration "rolling pin resting" — "No orders for today. Enjoy the chai." + "Add order" button.
- Pull to refresh = sync now.

### 5.5 Orders list (ORD-4)
- Segmented control: **Upcoming** | **All** | **Calendar**.
- Filter chips row (scrollable): status chips, "Unpaid", "Delivery", "Pickup".
- Search bar (expands from app bar): customer, item, #number.
- Upcoming groups by day headers ("Tomorrow · Sun 19 Oct · 4 orders · Rs 12,300").
- Calendar: month grid; each day shows order count as small stamp dots; tap day → that day's list in a sheet.
- Empty: "No orders yet. Share a WhatsApp message to Parchi to add your first one." with the 3-frame share tip.

### 5.6 Order detail (ORD-1…7, PAY-4, MSG)
- Top: `ParchiSlip` in `full` variant with large `StatusStamp`.
- **Status rail**: horizontal stepper of stamps (New → … → Delivered); current one pressed, next one as a ghost stamp; tap next to advance (with stamp animation). Cancel in overflow menu.
- Sections (each a sunken panel):
  1. **Items** — rows: qty (mono) × name (variant) … line total (mono). Custom notes in italic under the item with a pen icon.
  2. **Delivery** — type, date, window, address (tap → Google Maps), customer phone (tap → call / WhatsApp).
  3. **Money** — subtotal, delivery, discount, **Total**, Paid, **Due** (stamp colour if > 0). List of payments with method icon and proof thumbnail. Button "Record payment".
  4. **Messages** — suggested next message as a highlighted row ("Send ready message"), others in a list; sent log with timestamps ("Opened in WhatsApp · 4:12 pm").
  5. **Original message** — collapsible; shows raw WhatsApp text or transcript, with "Play voice note" if still on device.
- Sticky footer: [Send on WhatsApp] [Advance status → *Ready*] (stamp button).
- Overflow: Edit, Duplicate, Share receipt (image/PDF), Cancel order, Delete.

### 5.7 Capture: Paste (CAP-4)
Large multi-line paste area (`paperSunken`), "Paste from clipboard" chip, character count. Button "Read order" (stamp). If AI reading is off → "Continue" to manual form.

### 5.8 Capture: Review (CAP-5…14) — the most important screen
```
[app bar] ← Review order                     (⋯ Re-read · Fill manually · Discard)

┌ Original message (collapsed to 3 lines, expand) ─────────┐
│ "Assalam o alaikum, 2 pound chocolate cake Saturday ko…" │
│ ▶ 0:42 voice note   (if audio)                           │
└──────────────────────────────────────────────────────────┘

Customer                                     ← AiField-style
  [ Ayesha Khan ▾ ]   suggestions: Ayesha Khan (0300…), Ayesha R. · + New customer
  Phone [ +92 … ]

Items
  [1] × [Chocolate cake ▾] [2 lb ▾]   Rs 3,200   ← medium confidence → highlighted
        Note: "Happy Birthday Ali"
  [12] × [Cupcakes ▾] [—]             Rs 1,800
  ⚠ "red velvet slice" — not in your menu  [Pick item] [Add as custom]
  + Add item

Delivery
  (•) Delivery  ( ) Pickup
  Date [ Sat 18 Oct ]   Time [ 4:00 pm – ? ]  ← missing end time = highlighted
  Address [ House 12, Street 4, DHA Phase 5 ]

Payment
  Advance mentioned (JazzCash) — [ Record now ]

Missing info: delivery time                   ← warning panel
  [ Ask customer on WhatsApp ]

Notes [ Less sugar ]

─────────────────────────────────────────────
Total  Rs 5,000            [ Save order ]    ← sticky footer, stamp button
```
States:
- **Parsing:** skeleton slip with pen-shimmer; rotating status lines; "Fill manually instead" link always visible.
- **Queued (offline):** illustration + "Saved. We'll read it when you're back online." + "Fill manually now".
- **Not an order:** "This looks like a question, not an order." Buttons: "Create order anyway" / "Discard".
- **Error / quota:** clear message + manual fallback with raw text pinned at the top.
- Capacity warning inline under item: "You have 9 of 10 cakes booked for Saturday."
- Save → success snackbar "Order #1024 saved" with action "Send confirmation".
- Back with unsaved changes → confirm discard sheet; draft stays in queue unless discarded.

### 5.9 Capture queue
List of drafts with status chips (Waiting for internet, Reading…, Ready to review, Couldn't read). Tap → review. Swipe to discard.

### 5.10 Manual order form (CAP-4, ORD-5)
Same layout as Review without AI highlights. Customer search-or-create at top; item picker opens a catalog sheet with search and variant selection; quantity stepper.

### 5.11 Record payment (PAY-1…6)
- Header shows order #, total, paid, due.
- Amount (numL, mono, large), quick chips: "Full due (Rs 2,800)", "Half".
- Method segmented: Cash · JazzCash · Easypaisa · Bank · Other (with brand-neutral icons — don't use JazzCash/Easypaisa logos).
- Type: Advance / Partial / Final / Refund.
- Date & time, Transaction ID, Note.
- **Screenshot**: "Add screenshot" → picker; after OCR, fields fill with `AiField` highlights and a thumbnail; "Detected: JazzCash · Rs 2,000 · TID 0123456789".
- Duplicate TID → **blocking** dialog with no way to save (PAY-7, changed in Phase 6): "This transaction ID was already used — order #1011, Rs 2,000, 12 Oct." Actions: "Open that payment" / "Change the ID". Same for a screenshot already used. See §12.3.
- From share intent with no order: "Which order is this for?" list of suggested unpaid orders (same customer name if detected, nearest dates).

### 5.12 Prep list (PRP-1…5)
- Header: date selector, toggle "Group by time", toggle "Include new orders".
- Each aggregate row: big mono quantity, item + variant, and a checkbox (tick strikes through).
  ```
  ☐  7   Chocolate cake — 2 lb
         #1024  "Happy Birthday Ali"
         #1027  less sugar
  ☐  3   Chocolate cake — 1 lb
  ☐ 60   Cupcakes
  ```
- Rows from unconfirmed orders show a small `NEW` stamp.
- Footer: "Share list" (image styled as a kitchen ticket / text).
- Empty: "Nothing to prepare for this day."

### 5.13 Delivery list (DLV-1…4)
- Summary row: "5 deliveries · Rs 7,300 to collect".
- Sections: per time window, then Pickup.
- Each row: order #, customer, area, window, amount to collect (stamp if > 0), buttons: Map, Call, WhatsApp, ✓ Delivered.
- "✓ Delivered" opens a mini sheet: "Collected Rs 2,800 cash?" [Yes, full] [Different amount] [Not collected].
- Footer: "Send list to rider" (WhatsApp share with formatted text).

### 5.14 Customers list and detail (CUS-1…6)
- List: name, phone (mono), order count, outstanding (stamp if > 0). Sort: recent / name / most due. Search.
- Detail: header with name + call/WhatsApp buttons; **Khata panel** (Outstanding Rs X, Lifetime spent Rs Y, Orders N); addresses list; notes; order history (compact slips); "New order for Ayesha" button.

### 5.15 Catalog (CAT-1…5)
- Grid on wide screens, list on phones: photo (or initial in a paper square), name, price range, variant count, capacity.
- Product edit: name, Urdu name, unit, base price, photo, description, **Variants** (reorderable list: name + price), **"Customers also call it"** aliases (chip input with hint: "choc cake, chocolate wala"), daily capacity, active toggle.

### 5.16 Insights (INS-1…5)
- Period switcher: This week / This month / Custom.
- **Not** three stat cards. A ledger-style summary block:
  ```
  October so far
  Revenue ……………………… Rs 86,400
  Orders ………………………… 54
  Average order ………… Rs 1,600
  Outstanding …………… Rs 9,200  →
  ```
  (dotted leaders, mono numbers, Fraunces heading)
- Best sellers: horizontal bars (plain widgets, so they grow from the start edge in RTL; quantity/revenue toggle), bars in `brand`, top bar in `stamp`.
- Busiest days: 7 vertical bars (`fl_chart`), mirrored in RTL; busiest day in `stamp`.
- Top customers list.

### 5.17 Templates (MSG-1…3)
- List grouped by kind; language tabs (English / Roman Urdu / اردو).
- Editor: text area with placeholder chips to insert (`{customer_name}` shown as a friendly pill "Customer name"); live preview using a sample order.

### 5.18 Settings
Grouped list (sections: Business, Appearance, Language, WhatsApp, Reminders, Privacy & AI, Security, Sync, Data, Account). Each row: title, current value in `inkMuted`, chevron (mirrors in RTL).
- **Appearance:** mode (Light/Dark/System), preset swatch carousel with live parchi preview, Custom colours editor (§2.3), Reduce motion, Paper texture toggle.
- **Sync:** last synced, pending changes count, failed items with retry, "Sync now".
- **Account:** sign out, delete account (danger, re-auth flow).

## 6. RTL and Urdu

- Use `EdgeInsetsDirectional`, `AlignmentDirectional`, `PositionedDirectional`, `TextAlign.start/end` everywhere. A lint/grep check in CI flags `EdgeInsets.only(left:` / `right:`.
- Phone numbers, order numbers, money, times, and URLs are wrapped in LTR isolation (`Directionality(textDirection: TextDirection.ltr)` or Unicode LRI/PDI for inline text).
- Mixed content (Urdu sentence containing an English product name) relies on Unicode bidi; test with real samples.
- Nastaliq: never clip — no fixed heights on text containers; min row heights computed from text style.
- Swipe directions flip (advance status = swipe toward the reading direction's end).
- Charts: x-axis order reverses in RTL for weekdays.
- **Golden tests** for Today, Order detail, Review, Prep list in both directions (FE tickets).
- Translation tone: friendly, simple Urdu, not formal government Urdu. Keep common loanwords in Urdu script where people use them (آرڈر، ڈیلیوری، ایڈوانس).

## 7. Accessibility
- Touch targets ≥ 48×48 dp; stepper buttons 48 dp.
- Every icon-only button has a semantic label (EN + UR).
- Status and payment state never conveyed by colour alone (text label always present).
- Text scale: layouts reflow; slips grow vertically; footers become two rows at > 150%.
- Focus order logical in forms; `TextInputAction.next` chains.
- TalkBack: `ParchiSlip` merged semantics (one swipe = one order).
- Contrast: AA enforced by test for presets and by engine for custom colours.

## 8. States checklist (every screen)
| State | Pattern |
|---|---|
| Loading (local DB) | Rarely visible; if > 200 ms, skeleton slips (paperSunken blocks) |
| Loading (network) | Inline progress in the triggering control; never full-screen spinners |
| Empty | `EmptyState` with illustration + one action |
| Error | Inline message with icon + retry; never raw exception text |
| Offline | `OfflineBanner`; AI actions show queued state |
| Syncing | `SyncDot` only, no blocking UI |
| Permission denied | Explain why + "Open settings" |

## 9. Copy guidelines
- Short, warm, plain: "Order saved", "Couldn't read this message. Fill it in yourself?"
- Address the seller as "you"; no jargon ("sync" → "Saved to cloud" in user-facing text; "parse" → "read").
- Money always "Rs 3,200" (no "PKR", no decimals unless needed), in Urdu too, with Western digits and LTR isolation. Helpers in `core/l10n/formatters.dart`; dates/times always shown in Asia/Karachi.
- Dates: "Sat 18 Oct", "Tomorrow", "Today"; times "4 pm", "4:30 pm".
- All strings in ARB files; no hard-coded text in widgets.

## 10. Implementation notes
- Build the design system first (tokens, theme presets, custom theme engine, typography, core widgets) with a hidden **`/dev/gallery`** route showing every component in all states, both themes, both directions. Use it to review before building screens. Implemented in `lib/dev/` (DS-10): registered only when `kDebugMode`, so release builds have no route and tree-shake the code; reachable from More in debug. Its labels are English literals (dev tool, never shipped) — the one exception to the ARB-only rule. Preview toggles (light/dark, preset + sample custom theme, EN/UR, 1×/1.5×/2×) never change saved settings.
- Screens consume only `core/widgets` + tokens. No inline styling except layout.
- Keep widgets small: screen file < 300 lines; extract sections into private widgets in the same feature folder.
- Every screen has at least one widget test and one golden (light LTR); key screens also dark + RTL goldens.

## 11. Customer order page (web, Phase 6)

The customer's first contact with Pally. It must feel like **the seller's own menu card**, not a Pally store, and not like a template web shop. Same Kitchen Ledger language: paper, ink, one stamp colour, receipt numbers.

### 11.1 Principles
- **Mobile first, one column, one hand.** Most customers open it from WhatsApp or Instagram on a mid-range phone with slow data.
- **The seller is the brand.** Business name in Fraunces at the top, their colours (from their theme), their intro line. Pally appears only as a small footer line ("Order page by Pally") and in the free plan.
- **Order in under a minute:** menu → basket → details → done. No sign-up, no account, no app.
- **Urdu is equal**: EN/UR toggle at the top (remembers choice in `localStorage`), full RTL, Nastaliq for Urdu text, prices in the mono receipt face in both.
- Light theme only for v1 of the page (customers' browsers vary); follows `prefers-reduced-motion`.
- Budget: first load < 150 KB excluding product photos; usable before photos load; works without JavaScript enough to show "Please enable JavaScript to order" plus the seller's WhatsApp link.

### 11.2 Screens
1. **Menu** — header (name, intro, "Orders for: Tue 28 Oct onwards" from min notice, paused banner if paused); category chips that scroll the list; product rows: photo (square, rounded `slip` radius), name, short description (2 lines), price in mono ("from Rs 1,500" when variants differ). Tap → item sheet. Sticky **basket bar** at the bottom: "2 items · Rs 4,700 — View order" in ink, appears once something is added.
2. **Item sheet** — photo, name, description, variant chips (1 lb / 2 lb), quantity stepper (48 dp), optional note ("Message on cake", 120 chars), "Add · Rs 3,200".
3. **Your order** — the basket rendered as a **parchi slip** (perforated edge, mono prices, dotted leaders to totals), edit/remove per line, then:
   - Delivery or pickup (segmented; pickup shows the seller's area only, not their address).
   - Date: a horizontal day strip of the next 30 days; closed/full days are shown struck-through with "Full" / "Closed" (never hidden silently, so customers understand why).
   - Time slot chips from the seller's time windows.
   - Name, WhatsApp number (+92 prefilled, numeric keyboard), address (delivery only), note.
   - Consent checkbox + one-line notice (SEC §11.2), Turnstile check (invisible when possible).
   - **Place order** — the single stamp-coloured action.
4. **Placed** — a stamped "RECEIVED" parchi with request number and total; "{Seller} will confirm on WhatsApp"; payment box with the seller's account title, number (copy button), method; "Upload payment screenshot (optional)"; "Save this page to check your order" (status link). Never says "confirmed" until the seller accepts.
5. **Status** (`/s#t=…`) — order number, items, total, paid (verified only), balance, and a vertical stamp timeline: Received → Confirmed → Being made → On the way → Delivered (or "Declined: {reason}"). No address, no phone. "Message {seller} on WhatsApp" button.
6. **Paused / not found** — friendly illustration, "{Seller} isn't taking orders right now" with their WhatsApp link; not-found never reveals whether a slug exists.

### 11.3 States and errors (page)
Loading skeleton (paper lines), offline ("You're offline — your basket is saved, try again"), slot became full while ordering ("Friday just filled up — pick another day", basket kept), rate-limited ("Too many tries, wait a few minutes"), bot check failed (retry), server waking up (free tier cold start: "Getting the menu…" up to 10 s, then retry button).

### 11.4 Accessibility (page)
Semantic HTML (buttons, labels, landmarks), visible focus, 48 px targets, colour never the only signal (full days say "Full"), `lang`/`dir` set per language, contrast AA using the seller's theme corrected by the same engine rules as the app.

## 12. App screens added in Phase 6

### 12.1 Settings → Order page (WEB-1, WEB-9)
- Off/on switch; link name field with live availability and the full link shown in LTR mono; "Share link" and "Show QR" (QR as a stamped card).
- Products: checklist of catalogue items with "Shown on page" toggles (default off for new products).
- Intro text (140 chars), minimum notice, cutoffs and closed dates (CAPX-2), max orders per day (CAPX-1).
- Payment details shown to customers → §12.4.
- **Pause orders** (until a date) as a prominent secondary action; a paused page shows a banner on Today.
- Preview: "See what customers see" opens the page in the browser.

### 12.2 Requests inbox (WEB-6)
- Reached from Today's "Needs attention" ("3 new order requests") and the capture queue.
- Each request is a parchi with a **"REQUEST"** stamp, customer name, date/slot, items, total, and claimed payment (if a screenshot was uploaded: "Rs 1,000 claimed · not checked").
- Open → the existing Review screen layout (same `AiField`-style highlighting for anything unusual, e.g. new customer, day near capacity), actions: **Accept** (stamp), Edit then accept, **Decline** (reason chips: Full, Can't deliver there, Not available, Spam / other). Accept offers the WhatsApp confirmation message.

### 12.3 Payment checks (PAY-7…10)
- Duplicate TID or screenshot: blocking sheet (not a dialog with Save anyway), danger tone, shows the existing payment as a mini slip, actions "Open that payment" / "Change the ID" / "Cancel".
- "Needs checking" flags: amber `warning` chip on the payment row and the order's money panel, with the reason in plain words ("Screenshot is from before this order was made", "Amount is Rs 500 less than due").
- Verification: unverified payments show dashed borders and "Not checked" stamp; **Verify** asks the seller to confirm "I checked this in my JazzCash/Easypaisa/bank app"; **Reject** asks for a reason. Balances show "Paid Rs 2,000 · Rs 1,000 claimed, not checked".
- Payment history: a quiet timeline at the bottom of the payment ("Created by you · 12 Oct 4:10 pm", "Amount changed Rs 2,000 → Rs 2,500").

### 12.4 Settings → Payment details (PAY-11)
- List of accounts customers see (method, title, number in LTR mono with masking except last 4 when not editing).
- Add/change → sign in again → "Changes go live on Sat 25 Oct, 4:10 pm (24 hours). We'll show the old details until then." Pending change shown with a countdown and **Cancel change**.
- Banner on Today while a change is pending.

### 12.5 Growth tools (GROW-1…4)
- **Menu card**: Catalog → "Share menu card" → preview of a portrait card (paper, business name, products and prices in mono, QR to the order page) → share. EN/UR toggle.
- **Receipt image**: Order detail → "Send receipt" → the parchi as an image with payment details, then click-to-chat.
- **Win-back**: Customers → "Bring customers back" → segments (Last Eid, Regulars, Not seen in 60 days) with counts → pick template → send one by one (click-to-chat queue with "Next").
- **Balance reminders**: on a customer's khata, "Send polite reminder" (disabled with "Reminded 1 day ago" within 3 days).

### 12.6 Calendar capacity (CAPX-1)
Calendar days show a thin fill bar under the date (rule colour → warning at 80% → danger when full) and a "Full" stamp; closed days are struck through.
