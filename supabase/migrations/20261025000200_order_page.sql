-- WEB-01: order page data model (ARCH §16.2, SEC §11.7). Customers never
-- touch these tables: the public functions (WEB-02/04) use the service
-- role, and anon has no grants on anything.

-- Businesses: the page's link and settings ----------------------------------
alter table public.businesses
  add column public_slug text unique
    check (public_slug ~ '^[a-z0-9](?:[a-z0-9-]{1,30}[a-z0-9])$'),
  add column page_enabled boolean not null default false,
  add column page_paused_until timestamptz,
  -- intro (≤140), minNoticeHours, cutoff ("HH:MM"); more with CAPX-02.
  add column page_settings jsonb not null default '{}'
    check (jsonb_typeof(page_settings) = 'object'
           and pg_column_size(page_settings) <= 4096);

-- The owner edits the page switches directly (granted columns, BE-03); the
-- slug only through set_public_slug below.
grant update (page_enabled, page_paused_until, page_settings)
  on public.businesses to authenticated;

-- Products shown on the page (default hidden).
alter table public.products add column is_public boolean not null default false;

-- Slug rules ------------------------------------------------------------------
create or replace function public.is_reserved_slug(s text)
returns boolean
language sql immutable
set search_path = ''
as $$
  select s = any (array[
    'admin', 'administrator', 'api', 'app', 'assets', 'auth', 'billing', 'blog',
    'cdn', 'contact', 'dashboard', 'delete', 'docs', 'help', 'home', 'index',
    'login', 'logout', 'mail', 'new', 'order', 'orders', 'pally', 'parchi',
    'payment', 'payments', 'privacy', 'root', 'security', 'settings', 'shop',
    'signin', 'signup', 'static', 'status', 'store', 'support', 'system',
    'terms', 'test', 'www',
    -- impersonation-prone
    'easypaisa', 'jazzcash', 'meezan', 'hbl', 'ubl', 'whatsapp', 'meta',
    'google', 'official', 'verified', 'foodpanda', 'daraz'
  ]);
$$;

-- An old slug stays reserved for its business for 30 days after a change.
create table public.slug_holds (
  slug text primary key,
  business_id uuid not null references public.businesses(id) on delete cascade,
  held_until timestamptz not null
);
alter table public.slug_holds enable row level security;
revoke all on public.slug_holds from anon, authenticated;

-- Sliding-window counters for the public functions and slug checks.
create table public.rate_limits (
  key text not null,                -- 'ip:<hash>' | 'slug:<id>' | 'phone:<hash>' | 'slugcheck:<uid>'
  window_start timestamptz not null,
  count int not null default 0,
  primary key (key, window_start)
);
alter table public.rate_limits enable row level security;
revoke all on public.rate_limits from anon, authenticated;

-- Adds one hit to `key` in the current window; true while under `max`.
create or replace function public.rate_limit_hit(k text, max int, window_secs int)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  w timestamptz := to_timestamp(floor(extract(epoch from now()) / window_secs) * window_secs);
  n int;
begin
  insert into public.rate_limits as r (key, window_start, count)
    values (k, w, 1)
    on conflict (key, window_start) do update set count = r.count + 1
    returning count into n;
  delete from public.rate_limits where window_start < now() - interval '2 days';
  return n <= max;
end $$;
revoke all on function public.rate_limit_hit(text, int, int) from public, anon, authenticated;

-- Why `s` can't be this business's slug; null when it can.
create or replace function public.slug_problem(s text, bid uuid)
returns text
language sql stable
security definer
set search_path = public
as $$
  select case
    when s is null or s !~ '^[a-z0-9](?:[a-z0-9-]{1,30}[a-z0-9])$' or s like '%--%'
      then 'invalid'
    when public.is_reserved_slug(s) then 'reserved'
    when exists (select 1 from public.businesses where public_slug = s and id <> bid)
      then 'taken'
    when exists (select 1 from public.slug_holds
                 where slug = s and business_id <> bid and held_until > now())
      then 'taken'
  end;
$$;
revoke all on function public.slug_problem(text, uuid) from public, anon, authenticated;

-- Availability check for the settings field (30 checks/hour per user).
create or replace function public.check_public_slug(s text)
returns text                          -- null = available, else invalid|reserved|taken|rate_limited
language plpgsql
security definer
set search_path = public
as $$
declare
  bid uuid := (select business_id from public.business_members
               where user_id = auth.uid() and role = 'owner' limit 1);
begin
  if bid is null then raise exception 'not an owner' using errcode = '42501'; end if;
  if not public.rate_limit_hit('slugcheck:' || auth.uid(), 30, 3600) then
    return 'rate_limited';
  end if;
  return public.slug_problem(lower(s), bid);
end $$;
revoke all on function public.check_public_slug(text) from public, anon;
grant execute on function public.check_public_slug(text) to authenticated;

-- Sets (or clears, with null) the caller's slug; the old one is held 30 days.
create or replace function public.set_public_slug(s text)
returns text                          -- null = saved, else the problem
language plpgsql
security definer
set search_path = public
as $$
declare
  bid uuid := (select business_id from public.business_members
               where user_id = auth.uid() and role = 'owner' limit 1);
  old text;
  problem text;
begin
  if bid is null then raise exception 'not an owner' using errcode = '42501'; end if;
  s := nullif(lower(trim(s)), '');
  select public_slug into old from public.businesses where id = bid for update;
  if s is not distinct from old then return null; end if;
  if s is not null then
    problem := public.slug_problem(s, bid);
    if problem is not null then return problem; end if;
  end if;
  if old is not null then
    insert into public.slug_holds (slug, business_id, held_until)
      values (old, bid, now() + interval '30 days')
      on conflict (slug) do update
        set business_id = excluded.business_id, held_until = excluded.held_until;
  end if;
  delete from public.slug_holds where slug = s and business_id = bid;
  update public.businesses set public_slug = s, updated_at = now() where id = bid;
  return null;
end $$;
revoke all on function public.set_public_slug(text) from public, anon;
grant execute on function public.set_public_slug(text) to authenticated;

-- Order requests (WEB-04 inserts with the service role; WEB-06 resolves) -----
create table public.order_requests (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  request_number int not null,
  status text not null default 'new'
    check (status in ('new', 'accepted', 'declined', 'expired', 'spam')),
  customer_name text not null check (char_length(customer_name) between 1 and 60),
  customer_phone text not null,
  delivery_type public.delivery_type not null,
  delivery_date date not null,
  window_start time,
  window_end time,
  address_text text check (char_length(address_text) <= 300),
  items jsonb not null,
  priced jsonb not null,
  customer_note text check (char_length(customer_note) <= 500),
  status_token_hash text not null unique,
  accepted_order_id uuid references public.orders(id) on delete set null,
  decline_reason text,
  consent_at timestamptz not null,
  created_at timestamptz not null default now(),
  server_updated_at timestamptz not null default now(),
  unique (business_id, request_number)
);
create index order_requests_sync_idx on public.order_requests(business_id, server_updated_at);
create trigger b_set_server_updated_at before insert or update on public.order_requests
  for each row execute function public.set_server_updated_at();

alter table public.order_requests enable row level security;
create policy "members read" on public.order_requests for select to authenticated
  using (public.is_member(business_id));
-- No direct writes: inserts by the public-order function (service role),
-- status changes by an RPC in WEB-06.
revoke all on public.order_requests from anon;
revoke insert, update, delete on public.order_requests from authenticated;
