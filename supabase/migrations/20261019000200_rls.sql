-- BE-03: RLS and integrity (SEC §3). All authorization lives in Postgres;
-- the app's own checks are UX only.

-- Membership helpers ----------------------------------------------------------
create or replace function public.is_member(bid uuid)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.business_members
    where business_id = bid and user_id = auth.uid()
  );
$$;

create or replace function public.member_role(bid uuid)
returns public.member_role
language sql stable security definer
set search_path = public
as $$
  select role from public.business_members
  where business_id = bid and user_id = auth.uid();
$$;

revoke all on function public.is_member(uuid) from public, anon;
grant execute on function public.is_member(uuid) to authenticated;
revoke all on function public.member_role(uuid) from public, anon;
grant execute on function public.member_role(uuid) to authenticated;

-- No anonymous access to anything (defence in depth on top of RLS) ---------
revoke all on all tables in schema public from anon;
revoke all on all sequences in schema public from anon;
revoke all on all functions in schema public from anon;
alter default privileges in schema public revoke all on tables from anon;
alter default privileges in schema public revoke all on functions from anon;

-- Tenant tables: members read/insert/update; no DELETE (soft deletes) -------
do $$
declare
  t text;
begin
  foreach t in array array[
    'products','product_variants','customers','customer_addresses','orders',
    'order_items','payments','message_templates','message_log'
  ] loop
    execute format('alter table public.%I enable row level security', t);
    execute format(
      'create policy "members read" on public.%I for select to authenticated
         using (public.is_member(business_id))', t);
    execute format(
      'create policy "members insert" on public.%I for insert to authenticated
         with check (public.is_member(business_id))', t);
    execute format(
      'create policy "members update" on public.%I for update to authenticated
         using (public.is_member(business_id))
         with check (public.is_member(business_id))', t);
    -- Hard deletes only via the delete-account function (service role).
    execute format('revoke delete on public.%I from authenticated', t);
  end loop;
end $$;

-- businesses: read by members, updated by the owner, created only by RPC ----
alter table public.businesses enable row level security;
create policy "members read business" on public.businesses
  for select to authenticated using (public.is_member(id));
create policy "owner updates business" on public.businesses
  for update to authenticated
  using (public.member_role(id) = 'owner')
  with check (public.member_role(id) = 'owner');
revoke insert, delete on public.businesses from authenticated;

-- ai_daily_quota must not be client-editable. A column-level REVOKE does
-- nothing while a table-level UPDATE grant exists (Supabase grants one by
-- default), so grant UPDATE only on the editable columns instead.
revoke update on public.businesses from authenticated;
grant update (
  name, type, owner_name, whatsapp_phone, currency, timezone,
  default_delivery_charge, settings, updated_at, deleted_at
) on public.businesses to authenticated;

-- business_members: users see their own memberships; managed by RPC only ---
alter table public.business_members enable row level security;
create policy "see own memberships" on public.business_members
  for select to authenticated using (user_id = auth.uid());
revoke insert, update, delete on public.business_members from authenticated;

-- Server-only tables: RLS on, no policies, no grants -----------------------
alter table public.ai_usage enable row level security;
alter table public.ai_parse_log enable row level security;
revoke all on public.ai_usage, public.ai_parse_log from authenticated;

-- Cross-reference integrity ----------------------------------------------------
-- RLS checks business_id on the row itself; these triggers stop a row from
-- pointing at another business's rows, and stop business_id from changing.
create or replace function public.assert_same_business()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  ref record;
begin
  if tg_op = 'UPDATE' and new.business_id is distinct from old.business_id then
    raise exception 'business_id cannot change' using errcode = '42501';
  end if;

  for ref in
    select * from (values
      -- (child table, column, parent table)
      ('order_items',        'order_id',    'orders'),
      ('order_items',        'product_id',  'products'),
      ('order_items',        'variant_id',  'product_variants'),
      ('payments',           'order_id',    'orders'),
      ('payments',           'customer_id', 'customers'),
      ('product_variants',   'product_id',  'products'),
      ('customer_addresses', 'customer_id', 'customers'),
      ('orders',             'customer_id', 'customers'),
      ('message_log',        'order_id',    'orders'),
      ('message_log',        'customer_id', 'customers')
    ) as r(child, col, parent)
    where r.child = tg_table_name
  loop
    declare
      ref_id uuid;
      ok boolean;
    begin
      execute format('select ($1).%I', ref.col) into ref_id using new;
      continue when ref_id is null;            -- optional reference not set
      execute format(
        'select exists (select 1 from public.%I where id = $1 and business_id = $2)',
        ref.parent) into ok using ref_id, new.business_id;
      if not ok then
        raise exception 'cross-business reference: %.%', tg_table_name, ref.col
          using errcode = '42501';
      end if;
    end;
  end loop;
  return new;
end $$;

revoke all on function public.assert_same_business() from public, anon, authenticated;

do $$
declare
  t text;
begin
  foreach t in array array[
    'products','product_variants','customers','customer_addresses','orders',
    'order_items','payments','message_templates','message_log'
  ] loop
    execute format(
      'create trigger assert_same_business before insert or update on public.%I
         for each row execute function public.assert_same_business()', t);
  end loop;
end $$;
