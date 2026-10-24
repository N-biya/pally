# WhatsApp Cloud API automation: design (V2-H-01)

Status: **design only, not built.** Pally stays free, and Meta charges for
business-initiated messages, so V2-H-02 waits until the project has money.
Until then every customer message is sent by the seller through
click-to-chat (MSG epic).

## What it would do
Send the confirmation, reminder and "order ready" messages automatically
when an order changes status, and show the delivery status (sent / delivered /
read / failed) in the order's message log. If sending fails, fall back to
the existing click-to-chat button.

## Meta setup (once per seller)
1. Meta Business account, then business verification (documents; days to weeks).
2. A Meta app with the WhatsApp product, linked to that business.
3. A phone number registered to the WhatsApp Business Platform. **That number
   can't stay on the WhatsApp or WhatsApp Business phone app**: most home
   sellers would need a second number. This is the main adoption blocker.
4. A permanent System User access token with `whatsapp_business_messaging`.

Embedded Signup (Meta's hosted flow inside the app's web view) can do steps
1–4 per seller, but it requires Pally to be a Meta Tech Provider, which needs
its own business verification.

## Templates
Business-initiated messages must use pre-approved templates, one per
language (en, ur):

| Template | Category | Variables |
|---|---|---|
| `order_confirmation` | Utility | name, order #, items summary, date, total |
| `delivery_reminder` | Utility | name, order #, time window |
| `order_ready` | Utility | name, order #, pickup/delivery |
| `payment_reminder` | Utility | name, amount due |

The seller's editable templates (MSG-04) can't be sent as-is: Meta approves
the text up front. The automatic versions are fixed texts, and the editable
ones stay for click-to-chat.

## Architecture
- **Credentials:** a new `whatsapp_accounts` table (business_id,
  phone_number_id, waba_id, token encrypted with `pgsodium`/Vault). RLS:
  **no client read**. The app only sees "connected: yes/no". Never logged.
- **Sending:** edge function `wa-send` (JWT required; business from the
  caller's membership, never from the body). Called by the app after a status
  change, or by a database trigger on `orders.status`. It checks the seller's
  per-kind toggle, renders the template variables server-side, calls
  `POST /{phone_number_id}/messages`, and writes `message_log` with
  `channel = 'cloud_api'` and the returned message id.
- **Status webhook:** edge function `wa-webhook` (no JWT). Verifies Meta's
  `X-Hub-Signature-256` with the app secret, handles the GET challenge, and
  updates `message_log.delivery_status` by message id. It rejects anything
  unsigned and stores no message bodies.
- **Settings:** a toggle for each message kind and a "Connect WhatsApp"
  screen. Every send also writes a `message_log` row, as it does today.
- **Security (SEC §6/§8):** tokens server-side only, webhook signature
  check, per-business rate limit, and no customer phone or text in logs.

## Cost estimate (Pakistan, per-message pricing)
Meta bills each delivered template message by category and country.
Utility messages inside an open customer-service window (24 h after the
customer last wrote) are free. Outside it, a Pakistan utility message
costs roughly **US$0.004–0.01**. Check Meta's current rate card before
building.

| Seller size | Auto messages/month | Est. outside window (≈50%) | Est. cost/month |
|---|---|---|---|
| Small (100 orders) | 300 | 150 | ≈ US$0.6–1.5 |
| Busy (500 orders) | 1,500 | 750 | ≈ US$3–7.5 |

Free tier: Meta has offered a monthly allowance of free service
conversations, but it doesn't cover business-initiated templates. Payment
needs a card on the Meta account, which this project doesn't have yet.

## Decision
Not built. Revisit if sellers pay for Pally or Meta prices drop. The
click-to-chat flow (MSG) covers the same messages for free with one tap.
