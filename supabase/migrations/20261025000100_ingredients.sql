-- V2-C-01: ingredients and recipes. Tenant tables like the others
-- (ARCH §4.1, SEC §3): members read/insert/update, soft deletes only, LWW
-- sync triggers, cross-business reference checks.

create type public.ingredient_unit as enum ('g', 'kg', 'ml', 'l', 'pcs');

create table public.ingredients (
  id uuid primary key,
  business_id uuid not null references public.businesses(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  unit public.ingredient_unit not null,
  created_at timestamptz not null, updated_at timestamptz not null,
  server_updated_at timestamptz not null default now(), deleted_at timestamptz
);

-- How much of an ingredient one unit of a product (or one variant) takes,
-- in the ingredient's unit. variant_id null = every variant.
create table public.recipe_lines (
  id uuid primary key,
  business_id uuid not null references public.businesses(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  variant_id uuid references public.product_variants(id) on delete cascade,
  ingredient_id uuid not null references public.ingredients(id) on delete cascade,
  quantity numeric(10,2) not null check (quantity > 0),
  created_at timestamptz not null, updated_at timestamptz not null,
  server_updated_at timestamptz not null default now(), deleted_at timestamptz
);

do $$
declare
  t text;
begin
  foreach t in array array['ingredients', 'recipe_lines'] loop
    execute format(
      'create index %I on public.%I(business_id, server_updated_at)',
      t || '_sync_idx', t);
    execute format(
      'create trigger a_lww_guard before update on public.%I
         for each row execute function public.lww_guard()', t);
    execute format(
      'create trigger b_set_server_updated_at before insert or update on public.%I
         for each row execute function public.set_server_updated_at()', t);
    execute format(
      'create trigger assert_same_business before insert or update on public.%I
         for each row execute function public.assert_same_business()', t);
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
    execute format('revoke all on public.%I from anon', t);
    execute format('revoke delete on public.%I from authenticated', t);
  end loop;
end $$;

-- Cross-business references: same function as BE-03 with recipe_lines added.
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
      ('order_items',        'order_id',      'orders'),
      ('order_items',        'product_id',    'products'),
      ('order_items',        'variant_id',    'product_variants'),
      ('payments',           'order_id',      'orders'),
      ('payments',           'customer_id',   'customers'),
      ('product_variants',   'product_id',    'products'),
      ('customer_addresses', 'customer_id',   'customers'),
      ('orders',             'customer_id',   'customers'),
      ('message_log',        'order_id',      'orders'),
      ('message_log',        'customer_id',   'customers'),
      ('recipe_lines',       'product_id',    'products'),
      ('recipe_lines',       'variant_id',    'product_variants'),
      ('recipe_lines',       'ingredient_id', 'ingredients')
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

-- Retention (REL-02): purge soft-deleted rows of the new tables too.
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
  delete from public.recipe_lines      where deleted_at < cutoff;
  delete from public.ingredients       where deleted_at < cutoff;
  delete from public.product_variants  where deleted_at < cutoff;
  delete from public.products          where deleted_at < cutoff;
  delete from public.message_templates where deleted_at < cutoff;
  delete from public.expenses          where deleted_at < cutoff;
  delete from public.ai_parse_log      where created_at < now() - interval '30 days';
  delete from public.ai_usage
    where day < (now() at time zone 'Asia/Karachi')::date - 30;
end $$;
revoke all on function public.purge_expired() from public, anon, authenticated;
