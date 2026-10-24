-- V2-G-02: expense log. A tenant table like the others (ARCH §4.1, SEC §3):
-- members read/insert/update, soft deletes only, LWW sync triggers.

create type public.expense_category as enum ('ingredients', 'packaging', 'delivery', 'other');

create table public.expenses (
  id uuid primary key,
  business_id uuid not null references public.businesses(id) on delete cascade,
  date date not null,
  category public.expense_category not null,
  amount numeric(10,2) not null check (amount > 0),
  note text check (char_length(note) <= 500),
  -- Storage key of a receipt photo; reserved, the app doesn't upload yet.
  receipt_path text,
  created_at timestamptz not null, updated_at timestamptz not null,
  server_updated_at timestamptz not null default now(), deleted_at timestamptz
);

create index expenses_sync_idx on public.expenses(business_id, server_updated_at);

create trigger a_lww_guard before update on public.expenses
  for each row execute function public.lww_guard();
create trigger b_set_server_updated_at before insert or update on public.expenses
  for each row execute function public.set_server_updated_at();
create trigger assert_same_business before insert or update on public.expenses
  for each row execute function public.assert_same_business();

alter table public.expenses enable row level security;
create policy "members read" on public.expenses for select to authenticated
  using (public.is_member(business_id));
create policy "members insert" on public.expenses for insert to authenticated
  with check (public.is_member(business_id));
create policy "members update" on public.expenses for update to authenticated
  using (public.is_member(business_id))
  with check (public.is_member(business_id));
revoke all on public.expenses from anon;
revoke delete on public.expenses from authenticated;

-- Retention (REL-02): purge soft-deleted expenses after 90 days too.
create or replace function public.purge_expired()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  cutoff constant timestamptz := now() - interval '90 days';
begin
  delete from public.order_items       where deleted_at < cutoff;
  delete from public.payments          where deleted_at < cutoff;
  delete from public.message_log       where deleted_at < cutoff;
  delete from public.orders            where deleted_at < cutoff;
  delete from public.customer_addresses where deleted_at < cutoff;
  delete from public.customers         where deleted_at < cutoff;
  delete from public.product_variants  where deleted_at < cutoff;
  delete from public.products          where deleted_at < cutoff;
  delete from public.message_templates where deleted_at < cutoff;
  delete from public.expenses          where deleted_at < cutoff;
  delete from public.ai_parse_log      where created_at < now() - interval '30 days';
  delete from public.ai_usage
    where day < (now() at time zone 'Asia/Karachi')::date - 30;
end $$;
revoke all on function public.purge_expired() from public, anon, authenticated;
