-- WEB-04..08: order request intake, proofs, resolution, kill switch and
-- retention (ARCH §16.2–16.3, SEC §11.3, §11.6).

-- Request extras --------------------------------------------------------------
alter table public.order_requests
  add column claimed_amount numeric(10,2) check (claimed_amount is null or claimed_amount > 0),
  add column proof_path text,
  add column closed_at timestamptz;

-- Server-only config (global kill switch) ----------------------------------
create table public.app_config (
  key text primary key,
  value jsonb not null
);
alter table public.app_config enable row level security;
revoke all on public.app_config from anon, authenticated;
insert into public.app_config (key, value)
  values ('public_page_global_enabled', 'true')
  on conflict (key) do nothing;

-- Inserts a request with the next per-business number (service role only;
-- called by the public-order function after every check has passed).
create or replace function public.create_order_request(
  bid uuid,
  r jsonb,
  token_hash text
) returns int
language plpgsql
security definer
set search_path = public
as $$
declare
  n int;
begin
  perform pg_advisory_xact_lock(hashtext('order_requests:' || bid::text));
  select coalesce(max(request_number), 0) + 1 into n
    from public.order_requests where business_id = bid;
  insert into public.order_requests (
    business_id, request_number, customer_name, customer_phone,
    delivery_type, delivery_date, window_start, window_end, address_text,
    items, priced, customer_note, status_token_hash, consent_at
  ) values (
    bid, n, r->>'customerName', r->>'customerPhone',
    (r->>'deliveryType')::public.delivery_type, (r->>'deliveryDate')::date,
    (r->>'windowStart')::time, (r->>'windowEnd')::time, r->>'addressText',
    r->'items', r->'priced', r->>'customerNote', token_hash, now()
  );
  return n;
end $$;
revoke all on function public.create_order_request(uuid, jsonb, text) from public, anon, authenticated;
grant execute on function public.create_order_request(uuid, jsonb, text) to service_role;

-- Orders already booked for a day (capacity), counted by the functions.
create or replace function public.day_bookings(bid uuid, d date)
returns int
language sql stable
security definer
set search_path = public
as $$
  select (
    (select count(*) from public.orders
      where business_id = bid and delivery_date = d
        and deleted_at is null and status <> 'cancelled')
    + (select count(*) from public.order_requests
      where business_id = bid and delivery_date = d and status = 'new')
  )::int;
$$;
revoke all on function public.day_bookings(uuid, date) from public, anon, authenticated;
grant execute on function public.day_bookings(uuid, date) to service_role;

-- Accept / decline (WEB-06). Idempotent: repeating the same resolution is
-- fine; a request already resolved differently (e.g. on another phone)
-- returns false and changes nothing.
create or replace function public.resolve_order_request(
  rid uuid,
  new_status text,
  order_id uuid default null,
  reason text default null
) returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  r public.order_requests;
begin
  if new_status not in ('accepted', 'declined', 'spam') then
    raise exception 'bad status' using errcode = '22023';
  end if;
  select * into r from public.order_requests where id = rid for update;
  if r.id is null or not public.is_member(r.business_id) then
    raise exception 'not found' using errcode = '42501';
  end if;
  if r.status = new_status and r.accepted_order_id is not distinct from order_id then
    return true;
  end if;
  if r.status <> 'new' then return false; end if;
  update public.order_requests
    set status = new_status,
        accepted_order_id = case when new_status = 'accepted' then order_id end,
        decline_reason = case when new_status <> 'accepted' then left(reason, 200) end,
        closed_at = now()
    where id = rid;
  return true;
end $$;
revoke all on function public.resolve_order_request(uuid, text, uuid, text) from public, anon;
grant execute on function public.resolve_order_request(uuid, text, uuid, text) to authenticated;

-- Customer proofs: private bucket, uploaded only by the public-proof
-- function; members read (to copy into payment-proofs) and delete.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('request-proofs', 'request-proofs', false, 2097152,
        array['image/jpeg', 'image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- "{business}/{request}/{uuid}.jpg|webp" and the caller is a member.
create or replace function public.can_access_request_proof(object_name text)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select case
    when object_name ~* '^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f-]{36}\.(jpe?g|webp)$'
      then public.is_member(split_part(object_name, '/', 1)::uuid)
    else false
  end;
$$;
revoke all on function public.can_access_request_proof(text) from public, anon;
grant execute on function public.can_access_request_proof(text) to authenticated;

create policy "members read request proofs" on storage.objects
  for select to authenticated
  using (bucket_id = 'request-proofs' and public.can_access_request_proof(name));
create policy "members delete request proofs" on storage.objects
  for delete to authenticated
  using (bucket_id = 'request-proofs' and public.can_access_request_proof(name));

-- Retention (SEC §11.6) ---------------------------------------------------------
-- Rows only; proof files are removed by the purge-requests function, which
-- also calls this.
create or replace function public.purge_order_requests()
returns setof text                       -- proof paths whose rows were deleted
language plpgsql
security definer
set search_path = public
as $$
begin
  -- Unanswered for 7 days: expired.
  update public.order_requests
    set status = 'expired', closed_at = now()
    where status = 'new' and created_at < now() - interval '7 days';
  -- Accepted and closed 30+ days ago: customer fields cleared (the order
  -- keeps what the seller saved); their proof copies are returned first.
  return query
    select r.proof_path from public.order_requests r
      where r.status = 'accepted' and r.closed_at < now() - interval '30 days'
        and r.proof_path is not null;
  update public.order_requests
    set customer_name = '-', customer_phone = '', address_text = null,
        customer_note = null, proof_path = null
    where status = 'accepted' and closed_at < now() - interval '30 days'
      and customer_phone <> '';
  -- Declined / expired / spam 30+ days ago: deleted.
  return query
    with gone as (
      delete from public.order_requests
        where status in ('declined', 'expired', 'spam')
          and closed_at < now() - interval '30 days'
        returning proof_path
    )
    select gone.proof_path from gone;
  delete from public.rate_limits where window_start < now() - interval '2 days';
end $$;
revoke all on function public.purge_order_requests() from public, anon, authenticated;
grant execute on function public.purge_order_requests() to service_role;

-- WEB-08: when the seller deletes a customer, their requests go too
-- (matched by phone; returns the proof paths for the app to delete).
create or replace function public.delete_customer_requests(phone text)
returns setof text
language plpgsql
security definer
set search_path = public
as $$
declare
  bid uuid := (select business_id from public.business_members
               where user_id = auth.uid() limit 1);
begin
  if bid is null or phone is null or phone = '' then return; end if;
  return query
    with gone as (
      delete from public.order_requests r
        where r.business_id = bid and r.customer_phone = phone
        returning r.proof_path
    )
    select gone.proof_path from gone;
end $$;
revoke all on function public.delete_customer_requests(text) from public, anon;
grant execute on function public.delete_customer_requests(text) to authenticated;
