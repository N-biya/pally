# Parchi — Product Requirements Document (PRD)

| | |
|---|---|
| **Product** | Parchi (working name) |
| **Tagline** | WhatsApp orders, sorted. |
| **Platform** | Android (Flutter) |
| **Version** | 1.0 (MVP) + v2 backlog |
| **Owner** | BN |
| **Status** | Ready for build |
| **Business model** | Completely free (portfolio project) |

> **Name note:** *Parchi* (پرچی) is the slip of paper a seller writes an order on. It fits the receipt/ticket design language. Check Play Store and domain availability before release; alternatives: *Bahi*, *Order Daftar*.

---

## 1. Problem

Home-based sellers in Pakistan (bakers, caterers, home kitchens, clothing and lawn sellers, jewellery and craft makers, gift-hamper makers) run their whole business inside WhatsApp chats.

Typical pain:
- Orders are scattered across dozens of chats, voice notes, and forwarded screenshots.
- Messages are in Roman Urdu, Urdu, English, or a mix: *"2 pound chocolate cake Saturday ko chahiye, DHA phase 5, advance bhej diya hai"*.
- Sellers forget orders, miss delivery dates, or prepare the wrong variant.
- Advances and COD balances are tracked in memory or a paper register. Fake or reused payment screenshots slip through.
- Every evening the seller manually works out "what do I need to make tomorrow?"
- Following up with customers (confirmations, payment reminders, "your order is ready") is repetitive typing.

Existing tools (spreadsheets, generic order apps, WhatsApp Business catalog) don't understand messy Roman Urdu messages and don't fit the "chat first" way these sellers work.

## 2. Solution

An Android app where the seller **shares a WhatsApp message (text or voice note) into Parchi**, AI turns it into a structured order, and the app then runs the rest of the order's life: preparation, payment tracking, delivery, and customer messages.

Parchi never reads WhatsApp automatically in the MVP. The seller stays in control: share, review, save.

## 3. Goals and non-goals

### Goals
1. Turn a messy WhatsApp order into a saved, structured order in **under 20 seconds**.
2. Parse Roman Urdu / Urdu / English / mixed order messages with **≥ 90% field-level accuracy** on a real test set.
3. Give the seller a correct **daily prep list** and **delivery list** with zero manual calculation.
4. Make **outstanding payments** visible at a glance, per order and per customer.
5. Work fully **offline**, syncing when online.
6. Look and feel like a crafted product, not a template. Strong enough to be a portfolio centerpiece.
7. Run at **zero cost** on free tiers.

### Non-goals (MVP)
- Reading WhatsApp messages automatically (v2, opt-in, via notification listener).
- Sending WhatsApp messages automatically (requires paid WhatsApp Cloud API; out of scope).
- Multiple staff accounts (v2).
- iOS.
- Payments processing (Parchi records payments, it never moves money). Still true in Phase 6: the order page shows the seller's own account details; Pally never takes card payments or holds customer money.
- Accounting, tax, inventory of raw materials (ingredient planning is v2).

## 4. Target users

**Primary: the home seller (single person running the business)**

| Persona | Description | Key need |
|---|---|---|
| **Sana, home baker** (Lahore, 29) | 15–40 cake/dessert orders a week from Instagram + WhatsApp. Takes advances via JazzCash. | Never miss a date; know exactly what to bake each day. |
| **Uzma, home caterer** (Karachi, 45) | Bulk food orders for events (degs, per-kg items). Mostly voice notes in Urdu. | Voice note orders; delivery time slots; COD tracking. |
| **Hamza, clothing seller** (Faisalabad, 24) | Lawn suits and stitched clothes, sizes and colors, ships via courier. | Variants (size/color), advance vs COD, customer history. |

Common traits: Android phone (often mid-range, 3–4 GB RAM), patchy internet, comfortable with WhatsApp, not comfortable with complex software. Many prefer Urdu UI.

**Secondary: the customer** never uses Parchi. They only receive WhatsApp messages the seller sends from Parchi.

## 5. User journeys

### J1 — Order from a WhatsApp text
1. Customer sends an order in WhatsApp.
2. Seller long-presses the message(s) → Share → Parchi.
3. Parchi opens the **Review Order** screen with fields filled by AI. Uncertain fields are highlighted. Missing fields are listed.
4. Seller picks or confirms the customer (WhatsApp shares don't include the sender's number), fixes anything, taps **Save**.
5. Parchi offers **"Send confirmation"**, which opens WhatsApp with a pre-filled message.

### J2 — Order from a voice note
Same as J1, but the shared item is an audio file. Parchi transcribes and parses it, and shows the transcript beside the parsed fields.

### J3 — Offline capture
No internet → shared message is saved as a **Draft (waiting to read)**. When back online, it is parsed automatically and the seller gets a notification to review it.

### J4 — Morning routine
At a seller-chosen time, a notification: *"Today: 6 orders, 2 deliveries before 1 pm, Rs 4,500 to collect."* Seller opens **Today**, then the **Prep list** for what to make, then the **Delivery list** for routes and cash to collect.

### J5 — Recording a payment
Customer sends a JazzCash screenshot. Seller shares the image to Parchi → app reads amount, transaction ID, and date on-device → seller attaches it to the order. Duplicate transaction IDs are flagged.

### J6 — End of day
Seller marks orders delivered and cash collected. Unpaid balances move to the customer's khata. Evening notification lists tomorrow's unconfirmed orders.

## 6. Functional requirements (MVP)

Priority: **P0** = must ship, **P1** = should ship, **P2** = nice to have.

### 6.1 Account and onboarding
| ID | Requirement | P |
|---|---|---|
| ACC-1 | Sign in with Google or email + password. Email verification required for email accounts. | P0 |
| ACC-2 | Onboarding: business name, business type (bakery, food/catering, clothing, crafts, other), owner name, WhatsApp number. | P0 |
| ACC-3 | Onboarding: choose language (English / اردو) and theme. | P0 |
| ACC-4 | Onboarding: add first products (skippable), with type-specific suggestions (e.g. bakery: "Cake – 1 lb / 2 lb"). | P1 |
| ACC-5 | Sign out; delete account and all data from inside the app. | P0 |

### 6.2 Product catalog
| ID | Requirement | P |
|---|---|---|
| CAT-1 | Create/edit/archive products: name, optional Urdu name, base price, unit (piece, kg, lb, dozen, set, suit, box, custom), photo, description. | P0 |
| CAT-2 | Variants per product (e.g. size, flavor, color) each with its own price. | P0 |
| CAT-3 | **Aliases**: alternative names customers use ("choc cake", "chocolate wala") to improve AI matching. | P1 |
| CAT-4 | Optional daily capacity per product; warn when a day's orders exceed it. | P1 |
| CAT-5 | Reorder products; search. | P2 |

### 6.3 Customers
| ID | Requirement | P |
|---|---|---|
| CUS-1 | Customers created from orders or manually: name, phone, notes. | P0 |
| CUS-2 | Phone numbers normalized (e.g. 0300-1234567 → +923001234567); one customer per phone per business. | P0 |
| CUS-3 | Multiple saved addresses per customer with optional Google Maps link. | P0 |
| CUS-4 | Customer detail: order history, total spent, outstanding balance (khata). | P0 |
| CUS-5 | Import a contact from the phone's contacts (on demand, single contact picker, no bulk access). | P1 |
| CUS-6 | Search customers by name/phone. | P0 |

### 6.4 Order capture and AI parsing
| ID | Requirement | P |
|---|---|---|
| CAP-1 | Receive shared **text** from WhatsApp / WhatsApp Business / any app via Android share sheet. | P0 |
| CAP-2 | Receive shared **audio** (voice notes: .opus/.ogg/.m4a/.mp3), max 3 minutes. | P0 |
| CAP-3 | Receive shared **images** and route them to "Payment screenshot" flow (see 6.6). | P0 |
| CAP-4 | In-app capture: paste text, pick audio file, or manual order form. | P0 |
| CAP-5 | Understand WhatsApp multi-message copy format (`[17/10, 4:12 pm] Ayesha: ...`), using the sender name as a customer-name hint. | P0 |
| CAP-6 | AI extracts: customer name, items (product, variant, quantity, custom note), delivery type (delivery/pickup), date, time window, address, advance mentioned, general notes. | P0 |
| CAP-7 | Relative dates resolved using today's date and Asia/Karachi time ("kal", "parson", "Saturday ko", "next Friday"). | P0 |
| CAP-8 | Items matched to the catalog (product + variant) and priced automatically. Unmatched items kept as free-text lines with a manual price. | P0 |
| CAP-9 | Each extracted field has a confidence level (high/medium/low). Medium/low fields are visibly highlighted on the review screen. | P0 |
| CAP-10 | Missing required info (date, address for delivery, quantity) is listed with a one-tap "Ask customer" message. | P1 |
| CAP-11 | "Not an order" detection (e.g. "price kya hai?") → offer to save as a note or create manually. | P1 |
| CAP-12 | Original message / transcript is stored with the order and viewable anytime. | P0 |
| CAP-13 | Offline: captures are queued and parsed when online; seller is notified when ready to review. | P0 |
| CAP-14 | Seller can re-run parsing or switch to manual entry at any time. | P1 |

### 6.5 Orders
| ID | Requirement | P |
|---|---|---|
| ORD-1 | Order fields: number (#1024), customer, items, delivery type, date, time window, address, delivery charge, discount, total, notes, source. | P0 |
| ORD-2 | Fulfilment status: New → Confirmed → Preparing → Ready → Out for delivery → Delivered; plus Cancelled (with reason). Any status can move back one step. | P0 |
| ORD-3 | Payment status derived from payments: Unpaid / Partially paid / Paid / Overpaid. | P0 |
| ORD-4 | Views: Today, Tomorrow, This week, Calendar (month), All. Filters: status, payment status, delivery/pickup. Search by customer, item, order number. | P0 |
| ORD-5 | Edit any order; changes to items recalculate totals. | P0 |
| ORD-6 | Duplicate order ("repeat for another date"). | P1 |
| ORD-7 | Order receipt as a shareable image (styled like a parchi) and as PDF. | P1 |
| ORD-8 | Capacity warning when saving an order exceeds a product's daily capacity. | P1 |

### 6.6 Payments
| ID | Requirement | P |
|---|---|---|
| PAY-1 | Record payment: amount, method (cash, JazzCash, Easypaisa, bank transfer, other), type (advance, partial, final, refund), date, transaction reference, note. | P0 |
| PAY-2 | Attach a payment screenshot; on-device OCR pre-fills amount, transaction ID, date, and method. | P0 |
| PAY-3 | Duplicate transaction reference within the business is **blocked**, not just warned (changed 2026-10-24; see PAY-7). | P0 |
| PAY-4 | Balance shown on every order; customer khata shows total outstanding across orders. | P0 |
| PAY-5 | "Collect on delivery" amount computed per order and totalled on the delivery list. | P0 |
| PAY-6 | Screenshot can be shared into Parchi directly and matched to a suggested order (same customer, unpaid, closest date). | P1 |

### 6.7 Prep list and delivery list
| ID | Requirement | P |
|---|---|---|
| PRP-1 | Prep list for any date: items aggregated by product + variant with total quantity, from orders that are New, Confirmed, or Preparing. New (unconfirmed) orders are marked. | P0 |
| PRP-2 | Custom notes per item listed under the aggregate with order number ("#1024 – write *Happy Birthday Ali*"). | P0 |
| PRP-3 | Group by delivery time window (morning / afternoon / evening / custom) toggle. | P1 |
| PRP-4 | Tick off items as prepared (local checklist for the day). | P1 |
| PRP-5 | Share prep list as image or text (for a helper). | P1 |
| DLV-1 | Delivery list for a date: orders sorted by time window, with address, maps link, phone, amount to collect. | P0 |
| DLV-2 | Mark delivered and record cash collected from the list. | P0 |
| DLV-3 | Share the delivery list to a rider via WhatsApp as formatted text. | P1 |
| DLV-4 | Pickup orders shown in a separate section. | P0 |

### 6.8 Customer messages
| ID | Requirement | P |
|---|---|---|
| MSG-1 | Templates: Order confirmation, Ask for missing info, Payment reminder, Order ready, Out for delivery, Thank you / review request, plus custom templates. | P0 |
| MSG-2 | Placeholders: `{customer_name}`, `{order_number}`, `{items}`, `{items_short}` (one line, for "your order of …" — customer messages name orders by their items, not the seller's order number), `{delivery_date}`, `{delivery_time}`, `{total}`, `{paid}`, `{balance}`, `{business_name}`, `{address}`. | P0 |
| MSG-3 | Default templates in English and Roman Urdu and Urdu; seller can edit. | P0 |
| MSG-4 | Sending opens WhatsApp (or WhatsApp Business, per setting) with the message pre-filled; seller taps send. | P0 |
| MSG-5 | Log "opened in WhatsApp" per order so the seller sees which messages were sent. | P1 |
| MSG-6 | Contextual suggestions: after saving → confirmation; when marked Ready → ready message; when balance > 0 and delivered → payment reminder. | P1 |

### 6.9 Reminders (to the seller)
| ID | Requirement | P |
|---|---|---|
| REM-1 | Morning summary notification at a chosen time (default 8:00). | P0 |
| REM-2 | Evening notification listing tomorrow's unconfirmed or unpaid-advance orders (default 8:00 pm). | P1 |
| REM-3 | Reminder X hours before a delivery window if the order isn't Ready (default 2h). | P1 |
| REM-4 | Notification when queued offline captures are parsed. | P0 |
| REM-5 | All reminders configurable or off. | P0 |

### 6.10 Insights dashboard
| ID | Requirement | P |
|---|---|---|
| INS-1 | Revenue this week / month (delivered orders), orders count, average order value. | P0 |
| INS-2 | Total outstanding across all customers, with list. | P0 |
| INS-3 | Best-selling products (by quantity and revenue) for a period. | P1 |
| INS-4 | Top customers; repeat-customer rate. | P1 |
| INS-5 | Busiest days of the week chart. | P2 |

### 6.11 Settings
| ID | Requirement | P |
|---|---|---|
| SET-1 | Language: English / اردو (RTL). | P0 |
| SET-2 | Theme: light / dark / system; colour presets; **custom colours** (primary + accent). | P0 |
| SET-3 | WhatsApp app choice: WhatsApp or WhatsApp Business. | P0 |
| SET-4 | Business profile edit; default delivery charge; time-window presets. | P0 |
| SET-5 | Notification times. | P0 |
| SET-6 | App lock with fingerprint / device PIN. | P1 |
| SET-7 | Export orders, customers, and payments to CSV. | P1 |
| SET-8 | Sync status, last synced time, manual "sync now". | P0 |
| SET-9 | Delete account (all data, irreversible, with confirmation). | P0 |
| SET-10 | Privacy explanation: what is sent to AI and why. | P0 |

### 6.12 Customer side and trust (Phase 6)

**Why.** Customers don't want to scroll a WhatsApp chat or ask "what do you have?" to order one thing; they want an organised menu to order from. Shopify offers that, but it is built for card payments, stock and shipping, costs dollars, needs a card, and does nothing after the order. Pally's answer: **every seller gets an order page — a normal web link, no app for the customer — generated from the catalogue they already keep in Pally, and the order lands straight in the seller's app**, where prep, delivery, payments and messages already run.

**Positioning:** *Shopify gives you a shop window. Pally gives you the shop window and runs the kitchen behind it — with JazzCash/Easypaisa/bank payments, made-to-order dates and capacity, in Urdu, at a price home sellers can pay.*

**Principle:** Phase 6 opens Pally to the public internet and handles customer payment proofs, so **security and privacy are release gates, not polish** (SEC §11). Nothing in this phase goes public until its security tests pass.

#### Payment integrity (built first)
| ID | Requirement | P |
|---|---|---|
| PAY-7 | A transaction reference already used in the business **cannot be saved again**. The seller sees the existing payment (order, amount, date) and can open it; there is no "save anyway". References are compared normalised (trimmed, upper-case, spaces and dashes removed). Enforced on the phone **and** by a unique constraint on the server, so two phones or a crafted request can't bypass it. | P0 |
| PAY-8 | **Suspicious-payment checks** on every screenshot: same image already used (hash), screenshot date before the order existed, amount different from the balance due, transaction ID missing or unreadable. Each shows a "Needs checking" flag with the reason. | P0 |
| PAY-9 | **Verification state** per payment: *verified* (seller confirmed it in their JazzCash/Easypaisa/bank app), *unverified*, *rejected*. Payments the seller records are verified by default; payments a customer claims on the order page start *unverified* and **don't reduce the balance** until the seller verifies them. | P0 |
| PAY-10 | **Tamper-evident payment history**: every create, edit, verify, reject and delete is recorded (who, when, old/new amount) and shown on the payment. The history can't be edited or deleted from the app. | P1 |
| PAY-11 | Changing the payment details shown to customers (account name, JazzCash/Easypaisa number, IBAN) needs a fresh sign-in, shows a notice in the app, and is recorded in the history — so a stolen session can't quietly redirect customers' money. | P0 |

#### Customer order page
| ID | Requirement | P |
|---|---|---|
| WEB-1 | Seller turns on an order page in Settings: picks a link name (`…/sweettooth`), which products are shown, intro text, and which payment details to show. One tap to share the link (WhatsApp, Instagram bio, QR code). | P0 |
| WEB-2 | Customers open the link in any phone browser — **no app, no account**. They see the menu with photos, prices and variants, grouped by category, in English or Urdu. | P0 |
| WEB-3 | Customer picks items and quantities, a note per item (e.g. cake message), delivery or pickup, and a date and time slot. **Full days, closed days and past cutoffs are not offered** (CAPX-1, CAPX-2). | P0 |
| WEB-4 | Customer gives name, WhatsApp number, and an address only for delivery. A short privacy notice and a consent checkbox come before sending. | P0 |
| WEB-5 | After placing: a confirmation with the request number, total, the seller's payment details, and an optional payment-screenshot upload. | P0 |
| WEB-6 | Page orders arrive in the app as **order requests** with a notification. The seller accepts (it becomes a normal order, no AI needed), edits, or declines with a reason. Prices and totals are always recomputed by Pally, never taken from the browser. | P0 |
| WEB-7 | Customer gets a private status link (Received → Confirmed → Being made → On the way → Delivered) showing only order number, items, total, balance and status — no address or phone. It stops working 30 days after the order is closed. | P1 |
| WEB-8 | "Order on WhatsApp instead" pre-fills the basket as a WhatsApp message to the seller, for customers who prefer chatting. | P1 |
| WEB-9 | Seller can pause the page instantly ("Not taking orders until …"); the page says so politely. | P0 |
| WEB-10 | The page follows the seller's theme and the Kitchen Ledger look, loads fast on slow mobile data, and works on old Android browsers. | P1 |

#### Capacity and cutoffs
| ID | Requirement | P |
|---|---|---|
| CAPX-1 | Per-day capacity (ORD-8 product capacities plus an optional max orders per day) shown on the calendar as how full each day is; full days close on the order page automatically. | P0 |
| CAPX-2 | Closed dates and cutoffs: holidays, "Eid orders close on the 25th", minimum notice (e.g. order 2 days ahead), last order time for next-day delivery. | P0 |

#### Growth tools (sent on WhatsApp from the seller's own number)
| ID | Requirement | P |
|---|---|---|
| GROW-1 | **Menu card**: a WhatsApp-Status-ready image/PDF of the menu in the paper-and-stamp style, EN/UR, with the order-page link and QR. | P1 |
| GROW-2 | **Receipt image**: the parchi as an image with payment details, to send after confirming. | P1 |
| GROW-3 | **Win-back lists**: last Eid's customers (or any season), regulars, customers not seen for 60 days — each with a ready message for click-to-chat. | P1 |
| GROW-4 | **Polite balance reminders** for open khata balances: gentle wording, one tap, at most once every 3 days per customer. | P1 |

Profit per order (V2-C ingredient planning, V2-G expenses and profit) is pulled into Phase 6, after the order page.

#### Plans (decision needed before PLAN tickets)
| ID | Requirement | P |
|---|---|---|
| PLAN-1 | **Open decision: portfolio project or business.** If business: a free plan (app + order page with "Order page by Pally", up to ~30 page orders a month) and a paid plan in rupees (~Rs 500–1,500/month): unlimited orders, more AI reads, payment checks, profit reports, no branding / custom link, team accounts. | P2 |
| PLAN-2 | Limits are enforced on the server, never only in the app. Plans are paid by JazzCash/Easypaisa/bank transfer and confirmed by the Pally team. Pally never collects or holds customers' order money. | P2 |

## 7. v2 scope (specified in full in the ticket list)

| Area | Summary |
|---|---|
| **Auto-capture** | Opt-in Android notification listener reads incoming WhatsApp notifications and suggests "Looks like an order — add it?" in an inbox. |
| ~~Public order page~~ | **Moved to Phase 6** (§6.12): it is now the customer side of the product, not a v2 extra. |
| **Ingredient planning** | Recipes per product variant; shopping list for a date range. |
| **Team mode** | Owner, helper, and rider roles; rider app view of today's deliveries. |
| **Monthly report PDF** | Revenue, top items, top customers, outstanding. |
| **Home screen widget** | Today's orders and cash to collect. |
| **Expenses and profit** | Simple expense log, profit per month. |
| **Repeat orders** | One-tap "same as last time" for a customer. |
| **WhatsApp Cloud API** | *Optional, not free:* automatic confirmations. Spec only. |

## 8. Non-functional requirements

| Area | Requirement |
|---|---|
| **Performance** | Cold start < 2.5 s on a mid-range device (e.g. 4 GB RAM). Order list scroll at 60 fps with 2,000 orders. Parse result in < 6 s for text, < 15 s for 1-min voice (online). |
| **Offline** | Every feature except AI parsing works offline. No data loss on app kill or reboot. |
| **Reliability** | Sync is idempotent; retries with backoff; conflict policy documented. |
| **Accessibility** | WCAG AA contrast in all built-in themes; custom themes auto-corrected to AA. Touch targets ≥ 48 dp. TalkBack labels. Text scale up to 200% without broken layouts. |
| **Localization** | Full English and Urdu (RTL). Numbers and currency formatted per locale (Western digits by default in both, with "Rs" prefix). |
| **Security / privacy** | See `03-SECURITY-AND-ACCESS.md`. Row-level security on every table; AI keys server-side only; phone numbers redacted before AI; app lock option. |
| **Cost** | Runs on free tiers: Supabase Free, Gemini API free tier, no SMS, no paid services. |
| **App size** | APK (per ABI) < 30 MB. |
| **Min Android** | Android 7.0 (API 24). |

## 9. Free-tier constraints and how the product handles them

| Constraint | Impact | Handling |
|---|---|---|
| Supabase Free: 500 MB DB, 1 GB file storage, 5 GB egress, 2 projects | Enough for hundreds of sellers at portfolio scale. | Screenshots compressed (~150 KB). Voice notes are **not stored** server-side. |
| Supabase Free projects **pause after ~1 week of inactivity** | App would break during quiet weeks. | Scheduled GitHub Actions keep-alive ping every 3 days (free). |
| Gemini free tier: per-project request-per-minute and per-day caps; free-tier prompts may be used by Google to improve models | Heavy use can hit limits; privacy implication. | Per-business daily AI quota; queue + retry on 429; phone numbers redacted; disclosed in privacy screen and policy. |
| No SMS budget | No phone OTP login. | Google sign-in + email/password. |
| No paid WhatsApp API | Messages can't be auto-sent. | Pre-filled click-to-chat; seller taps send. |

## 10. Success metrics

Portfolio project, so metrics are for the case study:

| Metric | Target |
|---|---|
| Real sellers using it weekly | 3–5 |
| Orders created through AI capture vs manual | ≥ 70% via AI |
| AI field-level accuracy on test set (≥ 100 real messages) | ≥ 90% |
| Seller edits per AI-parsed order | ≤ 1 on average |
| Time from share to saved order | median < 20 s |
| Crash-free sessions | ≥ 99.5% |

## 11. Risks

| Risk | Mitigation |
|---|---|
| AI misreads quantity or date → wrong order | Mandatory review screen; confidence highlighting; never auto-save AI output. |
| Gemini free tier changes or rate limits | Provider abstraction in edge function; model name in config; graceful manual-entry fallback. |
| Supabase project pauses | Keep-alive job; app shows friendly "server waking up" retry. |
| Sellers don't trust sending data to AI | Clear privacy screen; redaction; manual mode always available. |
| WhatsApp changes share behaviour | Paste flow as fallback. |
| Looks generic | Dedicated design language in `04-FRONTEND-SPEC.md`; strict anti-generic rules. |
| Order page abused: fake orders, spam, scraping (Phase 6) | Bot check, rate limits, server-side prices and capacity, seller accepts every request; SEC §11. |
| Account takeover redirects customers' payments (Phase 6) | Fresh sign-in + notice + history for payment-detail changes (PAY-11). |
| Fake or reused payment screenshots | Hard block on reused transaction IDs (PAY-7), suspicious-payment checks (PAY-8), unverified state for customer claims (PAY-9). |

## 12. Release plan

| Phase | Content |
|---|---|
| **Alpha** (internal) | Phases 1–2 of the ticket list complete: capture, AI reading, orders, catalog, customers. |
| **Beta** (3–5 real sellers, Play closed testing) | + payments, prep/delivery, messages, reminders. |
| **1.0** (Play Store production) | + dashboard, settings, export, polish, privacy policy, demo video, case study. |
| **v2** | Backlog in `05-FEATURE-TICKETS.md`, prioritized by beta feedback. |
| **Phase 6** | Customer side and trust: payment integrity first, then the order page, capacity and cutoffs, growth tools, profit, plans (if a business). Security gate before the order page goes public. |

## 13. Open questions (decide during beta)
1. Should "New" orders be included in the prep list by default, or only Confirmed?
2. Do sellers want Urdu digits (۱۲۳) as an option?
3. Is a per-day AI quota of 60 parses enough for the busiest sellers?
4. Is Pally a portfolio project or a business? **Decided 2026-10-24: free only for now**; paid plans and paid services come later, after the owner approves. PLAN tickets stay on hold.
5. Order-page address: **decided 2026-10-24: the free `*.pages.dev` address for now**; a custom domain later with the paid step.
