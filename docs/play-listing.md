# Play Store listing (REL-03 draft)

Ready to paste into Play Console. Owner still needs to: create the Play Console developer account, check the name "Pally" is free, upload the signed AAB (`powershell -File tools/build_release.ps1 -Aab` with a real upload keystore), and take the screenshots below on the phone.

## Store listing — English

**App name (30):** Pally: WhatsApp Order Book

**Short description (80):** Turn WhatsApp orders into a tidy order book. Prep, payments and delivery sorted.

**Full description:**

Selling from home on WhatsApp? Pally turns messy chats into a tidy order book.

📩 SHARE AN ORDER, PALLY READS IT
Share a WhatsApp message or voice note into Pally — in Roman Urdu, Urdu or English — and it fills in the customer, items, date, time and address for you to check. Nothing is saved until you say so. No internet? It waits and reads the order when you're back online.

🧾 EVERY ORDER ON ONE SLIP
See today's orders by time slot, the whole week on a calendar, and each order as a clear slip with what's paid and what's due.

🍰 KNOW WHAT TO MAKE
The prep list adds up everything you need to make each day — "7 chocolate cakes, 60 cupcakes" — and warns you before you take on more than you can bake.

💸 PAYMENTS WITHOUT CONFUSION
Record cash, JazzCash, Easypaisa or bank transfers. Attach a payment screenshot and Pally reads the amount and transaction ID on your phone. Customer khata shows who still owes you.

🛵 DELIVERY DAY, SORTED
A delivery list with addresses, map links and cash to collect, ready to send to your rider on WhatsApp.

💬 MESSAGES IN ONE TAP
Ready-made confirmation, "on the way" and payment-reminder messages in English, Roman Urdu or Urdu — open in WhatsApp with one tap.

📊 SEE YOUR BUSINESS
Revenue, best sellers, busiest days and top customers.

🔒 PRIVATE BY DESIGN
Your data is encrypted on your phone, protected by an optional fingerprint lock, and only yours in the cloud. Phone numbers are removed before AI reads a message. Export everything to Excel, or delete your account from the app at any time. No ads.

Works in English and Urdu. Made for home bakers, caterers, boutiques and crafters in Pakistan.

## Store listing — Urdu (ur)

**App name:** Pally: واٹس ایپ آرڈر بک

**Short description:** واٹس ایپ کے آرڈر ایک صاف آرڈر بک میں۔ تیاری، ادائیگی اور ڈیلیوری آسان۔

**Full description:**

گھر سے واٹس ایپ پر کاروبار کرتے ہیں؟ Pally بکھری ہوئی چیٹس کو صاف آرڈر بک میں بدل دیتا ہے۔

📩 آرڈر شیئر کریں، Pally پڑھ لے گا — واٹس ایپ میسج یا وائس نوٹ (رومن اردو، اردو یا انگریزی) شیئر کریں؛ کسٹمر، چیزیں، تاریخ، وقت اور پتہ خود بھر جائیں گے، آپ بس چیک کر لیں۔ آپ کی اجازت کے بغیر کچھ محفوظ نہیں ہوتا۔ انٹرنیٹ نہیں؟ آرڈر انتظار کرے گا۔

🧾 ہر آرڈر ایک پرچی پر — آج کے آرڈر وقت کے حساب سے، پورا ہفتہ کیلنڈر پر، اور ہر آرڈر پر کتنا ادا ہوا اور کتنا باقی ہے۔

🍰 کیا بنانا ہے، پتہ رہے — تیاری کی فہرست روز کا پورا حساب جوڑ دیتی ہے اور حد سے زیادہ آرڈر لینے سے پہلے خبردار کرتی ہے۔

💸 ادائیگیاں صاف — کیش، JazzCash، Easypaisa یا بینک ٹرانسفر۔ اسکرین شاٹ لگائیں، رقم اور ٹرانزیکشن آئی ڈی فون پر ہی پڑھ لی جاتی ہے۔ کھاتہ دکھاتا ہے کس کے ذمے کتنا باقی ہے۔

🛵 ڈیلیوری آسان — پتے، نقشے کے لنک اور وصول کرنے والی رقم کے ساتھ فہرست، رائیڈر کو واٹس ایپ پر بھیجنے کے لیے تیار۔

💬 ایک ٹیپ میں میسج — کنفرمیشن، "راستے میں ہے" اور ادائیگی کی یاد دہانی کے تیار میسج۔

🔒 آپ کا ڈیٹا محفوظ — فون پر انکرپٹڈ، فنگر پرنٹ لاک، اور AI کو بھیجنے سے پہلے فون نمبر ہٹا دیے جاتے ہیں۔ کوئی اشتہار نہیں۔

## Graphics

| Asset | Spec | Source |
|---|---|---|
| App icon | 512×512 PNG | `app/assets/brand/play_store_icon.png` (from `tools/make_icons.py`) |
| Feature graphic | 1024×500 | To make: cream paper, logo left, "WhatsApp orders, sorted" in Fraunces, a parchi slip on the right. Use the app's design language, not stock art. |
| Phone screenshots (EN) | 1080×2400, 4–8 | Today · Review of a shared order · Order detail · Prep list · Delivery list · Record payment with screenshot · Insights |
| Phone screenshots (UR) | same | Same screens in Urdu |

Seed realistic sample data first (no real customer names or numbers in screenshots).

## Data safety form

Answers follow SEC §9. Everything is encrypted in transit; users can request deletion (in app and via the web page).

| Data type (Play category) | Collected | Shared | Purpose | Optional |
|---|---|---|---|---|
| Personal info → Name, Email address (the seller's account) | Yes | No | Account management | No |
| Personal info → Name, Phone number, Address (customers, entered by the seller) | Yes | Yes — message text with phone numbers removed goes to Google Gemini / Groq for AI reading, only when AI reading is on | App functionality | AI part optional |
| Financial info → Purchase history / other financial info (payment records, screenshots) | Yes | No | App functionality | Yes |
| Audio → Voice or sound recordings (voice notes shared by the seller) | Yes (processed, not stored) | Yes — Google Gemini / Groq for transcription, when AI reading is on | App functionality | Yes |
| Messages → Other in-app messages (shared WhatsApp text) | Yes | Yes — same AI services, phone numbers removed | App functionality | Yes |
| Photos → Photos (payment screenshots, product photos) | Yes | No | App functionality | Yes |

- Is data encrypted in transit? **Yes.**
- Can users request deletion? **Yes** — in the app (Settings → Account → Delete account) and at the deletion web page (`site/delete-account.html` once hosted).
- Privacy policy URL: the hosted `site/privacy.html`.
- No data is used for advertising; no analytics SDKs.

## Content rating (IARC questionnaire)

Category: **Utility / productivity**. No violence, sexual content, profanity, drugs, gambling or user-to-user public content; no location sharing; no purchases. Expected rating: **Everyone / 3+**.

## App access (for review)

Reviewers need an account: create a test seller account (email + password) with sample data, and give its login in Play Console → App access. Note that AI reading uses free-tier quotas.

## Release

1. Internal testing → closed testing with 3–5 sellers (QA-05) → production.
2. Signed AAB via `tools/build_release.ps1 -Aab` with the upload keystore (stored outside the repo; `key.properties` is git-ignored). Keep `build/symbols` for crash decoding.
3. Re-run the secret grep on the release AAB before upload (security-review open item 2).
