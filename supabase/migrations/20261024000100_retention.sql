-- REL-02 / SEC §9 retention, so the privacy policy's promises are enforced:
-- soft-deleted rows are removed for good after 90 days, AI metadata after
-- 30 days. Runs daily via pg_cron (included in Supabase Free).
--
-- Devices that haven't synced for more than 90 days won't receive a
-- tombstone that has been purged; that row then lingers only on that
-- phone (documented in ARCH §5, Deletes).

create or replace function public.purge_expired()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  cutoff constant timestamptz := now() - interval '90 days';
begin
  -- Children first is not required (cascades), but keeps counts predictable.
  delete from public.order_items       where deleted_at < cutoff;
  delete from public.payments          where deleted_at < cutoff;
  delete from public.message_log       where deleted_at < cutoff;
  delete from public.orders            where deleted_at < cutoff;
  delete from public.customer_addresses where deleted_at < cutoff;
  delete from public.customers         where deleted_at < cutoff;
  delete from public.product_variants  where deleted_at < cutoff;
  delete from public.products          where deleted_at < cutoff;
  delete from public.message_templates where deleted_at < cutoff;
  delete from public.ai_parse_log      where created_at < now() - interval '30 days';
  delete from public.ai_usage
    where day < (now() at time zone 'Asia/Karachi')::date - 30;
end $$;

-- Server-only: no client role may run it.
revoke all on function public.purge_expired() from public, anon, authenticated;

create extension if not exists pg_cron;

-- 03:15 Karachi (22:15 UTC); re-running the migration updates the job.
select cron.schedule('parchi-purge-expired', '15 22 * * *', 'select public.purge_expired()');
