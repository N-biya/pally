-- BE-02: schema (ARCH §4.1). Money is numeric(10,2) here and integer paisa
-- on the device; the app converts at the sync boundary.

-- Enums ---------------------------------------------------------------------
create type public.business_type as enum ('bakery','food','clothing','crafts','other');
create type public.member_role as enum ('owner','helper','rider');
create type public.order_status as enum ('new','confirmed','preparing','ready','out_for_delivery','delivered','cancelled');
create type public.order_source as enum ('whatsapp_text','whatsapp_voice','paste','manual','web');
create type public.delivery_type as enum ('delivery','pickup');
create type public.payment_method as enum ('cash','jazzcash','easypaisa','bank_transfer','other');
create type public.payment_kind as enum ('advance','partial','final','refund');
create type public.template_kind as enum ('confirmation','ask_missing_info','payment_reminder','ready','out_for_delivery','thank_you','custom');
create type public.product_unit as enum ('piece','kg','lb','dozen','set','suit','box','custom');

-- Tables ----------------------------------------------------------------------
create table public.businesses (
  id uuid primary key,
  name text not null check (char_length(name) between 1 and 80),
  type public.business_type not null,
  owner_name text,
  whatsapp_phone text,
  currency text not null default 'PKR',
  timezone text not null default 'Asia/Karachi',
  default_delivery_charge numeric(10,2) not null default 0,
  settings jsonb not null default '{}',
  ai_daily_quota int not null default 60,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  server_updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table public.business_members (
  business_id uuid not null references public.businesses(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role public.member_role not null default 'owner',
  created_at timestamptz not null default now(),
  primary key (business_id, user_id)
);
create index business_members_user_idx on public.business_members(user_id);

create table public.products (
  id uuid primary key,
  business_id uuid not null references public.businesses(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  name_ur text,
  description text,
  unit public.product_unit not null default 'piece',
  unit_label text,
  base_price numeric(10,2) not null default 0 check (base_price >= 0),
  aliases text[] not null default '{}',
  daily_capacity numeric(10,2),
  image_path text,
  is_active boolean not null default true,
  sort_order int not null default 0,
  created_at timestamptz not null, updated_at timestamptz not null,
  server_updated_at timestamptz not null default now(), deleted_at timestamptz
);

create table public.product_variants (
  id uuid primary key,
  business_id uuid not null references public.businesses(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  name text not null,
  price numeric(10,2) not null check (price >= 0),
  is_active boolean not null default true,
  sort_order int not null default 0,
  created_at timestamptz not null, updated_at timestamptz not null,
  server_updated_at timestamptz not null default now(), deleted_at timestamptz
);

create table public.customers (
  id uuid primary key,
  business_id uuid not null references public.businesses(id) on delete cascade,
  name text not null,
  phone text,
  notes text,
  created_at timestamptz not null, updated_at timestamptz not null,
  server_updated_at timestamptz not null default now(), deleted_at timestamptz
);
create unique index customers_business_phone_uq
  on public.customers(business_id, phone) where phone is not null and deleted_at is null;

create table public.customer_addresses (
  id uuid primary key,
  business_id uuid not null references public.businesses(id) on delete cascade,
  customer_id uuid not null references public.customers(id) on delete cascade,
  label text,
  address_text text not null,
  area text,
  maps_url text,
  is_default boolean not null default false,
  created_at timestamptz not null, updated_at timestamptz not null,
  server_updated_at timestamptz not null default now(), deleted_at timestamptz
);

create table public.orders (
  id uuid primary key,
  business_id uuid not null references public.businesses(id) on delete cascade,
  order_number int not null,
  customer_id uuid references public.customers(id) on delete set null,
  status public.order_status not null default 'new',
  source public.order_source not null,
  delivery_type public.delivery_type not null default 'delivery',
  delivery_date date,
  window_start time,
  window_end time,
  address_text text,
  maps_url text,
  delivery_charge numeric(10,2) not null default 0,
  discount numeric(10,2) not null default 0,
  subtotal numeric(10,2) not null default 0,
  total numeric(10,2) not null default 0,
  notes text,
  raw_message text,
  parse_job_id uuid,
  cancelled_reason text,
  confirmed_at timestamptz, delivered_at timestamptz,
  created_at timestamptz not null, updated_at timestamptz not null,
  server_updated_at timestamptz not null default now(), deleted_at timestamptz
);
create index orders_business_date_idx on public.orders(business_id, delivery_date);
create index orders_customer_idx on public.orders(customer_id);

create table public.order_items (
  id uuid primary key,
  business_id uuid not null references public.businesses(id) on delete cascade,
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  variant_id uuid references public.product_variants(id) on delete set null,
  item_name text not null,
  variant_name text,
  quantity numeric(10,2) not null check (quantity > 0),
  unit_price numeric(10,2) not null check (unit_price >= 0),
  line_total numeric(10,2) not null,
  custom_note text,
  sort_order int not null default 0,
  created_at timestamptz not null, updated_at timestamptz not null,
  server_updated_at timestamptz not null default now(), deleted_at timestamptz
);
create index order_items_order_idx on public.order_items(order_id);

create table public.payments (
  id uuid primary key,
  business_id uuid not null references public.businesses(id) on delete cascade,
  order_id uuid not null references public.orders(id) on delete cascade,
  customer_id uuid references public.customers(id) on delete set null,
  amount numeric(10,2) not null check (amount > 0),
  method public.payment_method not null,
  kind public.payment_kind not null,
  transaction_ref text,
  paid_at timestamptz not null,
  proof_path text,
  ocr_text text,
  note text,
  created_at timestamptz not null, updated_at timestamptz not null,
  server_updated_at timestamptz not null default now(), deleted_at timestamptz
);
create index payments_order_idx on public.payments(order_id);
create index payments_txref_idx on public.payments(business_id, transaction_ref)
  where transaction_ref is not null;

create table public.message_templates (
  id uuid primary key,
  business_id uuid not null references public.businesses(id) on delete cascade,
  kind public.template_kind not null,
  language text not null check (language in ('en','ur','ur_roman')),
  title text not null,
  body text not null check (char_length(body) <= 2000),
  is_default boolean not null default false,
  created_at timestamptz not null, updated_at timestamptz not null,
  server_updated_at timestamptz not null default now(), deleted_at timestamptz
);

create table public.message_log (
  id uuid primary key,
  business_id uuid not null references public.businesses(id) on delete cascade,
  order_id uuid references public.orders(id) on delete cascade,
  customer_id uuid references public.customers(id) on delete set null,
  template_kind public.template_kind,
  opened_at timestamptz not null,
  created_at timestamptz not null, updated_at timestamptz not null,
  server_updated_at timestamptz not null default now(), deleted_at timestamptz
);

-- Server-only (never synced to the device)
create table public.ai_usage (
  business_id uuid not null references public.businesses(id) on delete cascade,
  day date not null,
  count int not null default 0,
  primary key (business_id, day)
);

create table public.ai_parse_log (                -- metadata only, no message content
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  input_type text not null,
  model text not null,
  latency_ms int,
  status text not null,
  error_code text,
  created_at timestamptz not null default now()
);

-- Pull cursors (per-table server_updated_at) -------------------------------
create index products_sync_idx on public.products(business_id, server_updated_at);
create index product_variants_sync_idx on public.product_variants(business_id, server_updated_at);
create index customers_sync_idx on public.customers(business_id, server_updated_at);
create index customer_addresses_sync_idx on public.customer_addresses(business_id, server_updated_at);
create index orders_sync_idx on public.orders(business_id, server_updated_at);
create index order_items_sync_idx on public.order_items(business_id, server_updated_at);
create index payments_sync_idx on public.payments(business_id, server_updated_at);
create index message_templates_sync_idx on public.message_templates(business_id, server_updated_at);
create index message_log_sync_idx on public.message_log(business_id, server_updated_at);

-- Sync triggers (ARCH §4.1, §5) --------------------------------------------
-- Last-write-wins: an incoming row older than the stored one is ignored
-- (returns OLD), which makes pushes idempotent and order-independent.
create or replace function public.lww_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.updated_at < old.updated_at then
    return old;
  end if;
  return new;
end $$;

-- Pull cursor. Skips no-op updates (e.g. one lww_guard rejected) so clients
-- don't re-pull unchanged rows.
create or replace function public.set_server_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and new is not distinct from old then
    return new;
  end if;
  new.server_updated_at = now();
  return new;
end $$;

-- Triggers fire in name order: a_lww_guard before b_set_server_updated_at.
do $$
declare
  t text;
begin
  foreach t in array array[
    'businesses','products','product_variants','customers','customer_addresses',
    'orders','order_items','payments','message_templates','message_log'
  ] loop
    execute format(
      'create trigger a_lww_guard before update on public.%I
         for each row execute function public.lww_guard()', t);
    execute format(
      'create trigger b_set_server_updated_at before insert or update on public.%I
         for each row execute function public.set_server_updated_at()', t);
  end loop;
end $$;
