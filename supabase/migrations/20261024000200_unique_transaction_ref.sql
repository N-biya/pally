-- PSEC-01 (PRD PAY-7): a transaction ID can be used once per business.
-- Normalised exactly like normalizeTransactionRef() in the app: upper-case,
-- spaces/tabs/line breaks/dashes removed, empty -> null.

alter table public.payments
  add column transaction_ref_norm text generated always as (
    nullif(upper(regexp_replace(coalesce(transaction_ref, ''), '[ \t\r\n-]', '', 'g')), '')
  ) stored;

-- The old non-unique lookup index is replaced by the unique one.
drop index if exists public.payments_txref_idx;
create unique index payments_txref_uq
  on public.payments (business_id, transaction_ref_norm)
  where transaction_ref_norm is not null and deleted_at is null;
