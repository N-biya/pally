-- BE-06: RLS + storage security suite (SEC §10). Runs as one transaction and
-- ROLLS BACK, so it is safe against any database:
--   supabase db query --linked -f supabase/tests/rls_security_test.sql
--   supabase db query --local  -f supabase/tests/rls_security_test.sql
-- Any failed check raises 'FAIL: ...' and aborts; success ends with a row
-- 'ALL SECURITY TESTS PASSED'.

begin;

-- Helpers in a throwaway schema (dropped by the final ROLLBACK) -------------
create schema rls_test;
grant usage on schema rls_test to anon, authenticated;

create function rls_test.act_as(uid uuid) returns void language plpgsql as $$
begin
  execute 'reset role';
  if uid is null then
    perform set_config('request.jwt.claims', '{"role":"anon"}', true);
    execute 'set local role anon';
  else
    perform set_config('request.jwt.claims',
      json_build_object('sub', uid, 'role', 'authenticated')::text, true);
    execute 'set local role authenticated';
  end if;
end $$;

create function rls_test.as_admin() returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '', true);
end $$;

-- The statement must fail (RLS, privilege, trigger or constraint).
create function rls_test.must_fail(stmt text, label text) returns void
language plpgsql as $$
begin
  begin
    execute stmt;
  exception when others then
    return;                                   -- failed as expected
  end;
  raise exception 'FAIL: % — statement succeeded', label;
end $$;

-- The statement (a SELECT returning one bigint) must equal `expected`.
create function rls_test.must_count(stmt text, expected bigint, label text)
returns void language plpgsql as $$
declare
  got bigint;
begin
  execute stmt into got;
  if got is distinct from expected then
    raise exception 'FAIL: % — expected %, got %', label, expected, got;
  end if;
end $$;

grant execute on all functions in schema rls_test to anon, authenticated;

-- Fixture ids -------------------------------------------------------------
create table rls_test.ids as select
  'a0000000-0000-4000-8000-000000000001'::uuid as user_a,
  'b0000000-0000-4000-8000-000000000001'::uuid as user_b,
  'a0000000-0000-4000-8000-0000000000b1'::uuid as biz_a,
  'b0000000-0000-4000-8000-0000000000b1'::uuid as biz_b;
grant select on rls_test.ids to anon, authenticated;

insert into auth.users (id, email, aud, role)
select user_a, 'rls-test-a@example.invalid', 'authenticated', 'authenticated' from rls_test.ids
union all
select user_b, 'rls-test-b@example.invalid', 'authenticated', 'authenticated' from rls_test.ids;

-- Each user onboards through the RPC (the only way to create a business).
select rls_test.act_as(user_a) from rls_test.ids;
select public.create_business(biz_a, 'A Bakes', 'bakery', 'Ayesha', '+923001111111') from rls_test.ids;
select rls_test.act_as(user_b) from rls_test.ids;
select public.create_business(biz_b, 'B Kitchen', 'food', null, null) from rls_test.ids;

-- User A creates one row in every tenant table.
select rls_test.act_as(user_a) from rls_test.ids;
insert into products (id, business_id, name, base_price, created_at, updated_at)
  values ('a0000000-0000-4000-8000-000000000101', (select biz_a from rls_test.ids), 'Cake', 3200, now(), now());
insert into product_variants (id, business_id, product_id, name, price, created_at, updated_at)
  values ('a0000000-0000-4000-8000-000000000201', (select biz_a from rls_test.ids),
          'a0000000-0000-4000-8000-000000000101', '2 lb', 4800, now(), now());
insert into customers (id, business_id, name, phone, created_at, updated_at)
  values ('a0000000-0000-4000-8000-000000000301', (select biz_a from rls_test.ids), 'Sana', '+923002222222', now(), now());
insert into customer_addresses (id, business_id, customer_id, address_text, created_at, updated_at)
  values ('a0000000-0000-4000-8000-000000000401', (select biz_a from rls_test.ids),
          'a0000000-0000-4000-8000-000000000301', 'House 1', now(), now());
insert into orders (id, business_id, order_number, customer_id, source, total, created_at, updated_at)
  values ('a0000000-0000-4000-8000-000000000501', (select biz_a from rls_test.ids), 1,
          'a0000000-0000-4000-8000-000000000301', 'manual', 4800, now(), now());
insert into order_items (id, business_id, order_id, product_id, item_name, quantity, unit_price, line_total, created_at, updated_at)
  values ('a0000000-0000-4000-8000-000000000601', (select biz_a from rls_test.ids),
          'a0000000-0000-4000-8000-000000000501', 'a0000000-0000-4000-8000-000000000101',
          'Cake', 1, 4800, 4800, now(), now());
insert into payments (id, business_id, order_id, amount, method, kind, paid_at, created_at, updated_at)
  values ('a0000000-0000-4000-8000-000000000701', (select biz_a from rls_test.ids),
          'a0000000-0000-4000-8000-000000000501', 2000, 'cash', 'advance', now(), now(), now());
insert into message_log (id, business_id, order_id, opened_at, created_at, updated_at)
  values ('a0000000-0000-4000-8000-000000000801', (select biz_a from rls_test.ids),
          'a0000000-0000-4000-8000-000000000501', now(), now(), now());
insert into expenses (id, business_id, date, category, amount, created_at, updated_at)
  values ('a0000000-0000-4000-8000-000000000901', (select biz_a from rls_test.ids),
          current_date, 'ingredients', 1500, now(), now());
insert into ingredients (id, business_id, name, unit, created_at, updated_at)
  values ('a0000000-0000-4000-8000-000000000a01', (select biz_a from rls_test.ids),
          'Flour', 'kg', now(), now());

-- 1. Onboarding RPC --------------------------------------------------------
select rls_test.must_count(
  'select count(*) from message_templates', 18, 'A got 18 default templates');
select rls_test.must_fail(
  $$select public.create_business(gen_random_uuid(), 'Second', 'other')$$,
  'second business for the same user');
select rls_test.as_admin();
insert into auth.users (id, email, aud, role)
  values ('c0000000-0000-4000-8000-000000000001', 'rls-test-c@example.invalid', 'authenticated', 'authenticated');
select rls_test.act_as('c0000000-0000-4000-8000-000000000001');
select rls_test.must_fail(
  $$select public.create_business(gen_random_uuid(), 'C', 'other', null, '03001234567')$$,
  'non-E.164 phone rejected');
select rls_test.must_fail(
  $$select public.create_business(gen_random_uuid(), '   ', 'other')$$,
  'blank name rejected');
select rls_test.must_fail(
  $$insert into businesses (id, name, type) values (gen_random_uuid(), 'Direct', 'other')$$,
  'businesses cannot be inserted directly');
select rls_test.must_fail(
  $$insert into business_members (business_id, user_id) select biz_a, 'c0000000-0000-4000-8000-000000000001' from rls_test.ids$$,
  'cannot add yourself to another business');

-- 2. B cannot see anything of A's, in every table --------------------------
select rls_test.act_as(user_b) from rls_test.ids;
do $$
declare t text;
begin
  foreach t in array array['products','product_variants','customers','customer_addresses',
    'orders','order_items','payments','message_templates','message_log','expenses','ingredients','recipe_lines'] loop
    perform rls_test.must_count(
      format('select count(*) from %I where business_id = (select biz_a from rls_test.ids)', t),
      0, 'B reads A''s ' || t);
  end loop;
end $$;
select rls_test.must_count(
  'select count(*) from businesses where id = (select biz_a from rls_test.ids)', 0, 'B reads A''s business');
select rls_test.must_count(
  'select count(*) from business_members where business_id = (select biz_a from rls_test.ids)', 0,
  'B reads A''s memberships');
select rls_test.must_count('select count(*) from message_templates', 18, 'B sees only own templates');

-- 3. B cannot insert into A's business, in every table ----------------------
select rls_test.must_fail($$insert into products (id, business_id, name, created_at, updated_at)
  select gen_random_uuid(), biz_a, 'x', now(), now() from rls_test.ids$$, 'B inserts A product');
select rls_test.must_fail($$insert into product_variants (id, business_id, product_id, name, price, created_at, updated_at)
  select gen_random_uuid(), biz_a, 'a0000000-0000-4000-8000-000000000101', 'x', 1, now(), now() from rls_test.ids$$, 'B inserts A variant');
select rls_test.must_fail($$insert into customers (id, business_id, name, created_at, updated_at)
  select gen_random_uuid(), biz_a, 'x', now(), now() from rls_test.ids$$, 'B inserts A customer');
select rls_test.must_fail($$insert into customer_addresses (id, business_id, customer_id, address_text, created_at, updated_at)
  select gen_random_uuid(), biz_a, 'a0000000-0000-4000-8000-000000000301', 'x', now(), now() from rls_test.ids$$, 'B inserts A address');
select rls_test.must_fail($$insert into orders (id, business_id, order_number, source, created_at, updated_at)
  select gen_random_uuid(), biz_a, 9, 'manual', now(), now() from rls_test.ids$$, 'B inserts A order');
select rls_test.must_fail($$insert into order_items (id, business_id, order_id, item_name, quantity, unit_price, line_total, created_at, updated_at)
  select gen_random_uuid(), biz_a, 'a0000000-0000-4000-8000-000000000501', 'x', 1, 1, 1, now(), now() from rls_test.ids$$, 'B inserts A item');
select rls_test.must_fail($$insert into payments (id, business_id, order_id, amount, method, kind, paid_at, created_at, updated_at)
  select gen_random_uuid(), biz_a, 'a0000000-0000-4000-8000-000000000501', 1, 'cash', 'partial', now(), now(), now() from rls_test.ids$$, 'B inserts A payment');
select rls_test.must_fail($$insert into message_templates (id, business_id, kind, language, title, body, created_at, updated_at)
  select gen_random_uuid(), biz_a, 'custom', 'en', 'x', 'x', now(), now() from rls_test.ids$$, 'B inserts A template');
select rls_test.must_fail($$insert into message_log (id, business_id, opened_at, created_at, updated_at)
  select gen_random_uuid(), biz_a, now(), now(), now() from rls_test.ids$$, 'B inserts A message log');
select rls_test.must_fail($$insert into ingredients (id, business_id, name, unit, created_at, updated_at)
  select gen_random_uuid(), biz_a, 'Flour', 'kg', now(), now() from rls_test.ids$$, 'B inserts A ingredient');
select rls_test.must_fail($$insert into expenses (id, business_id, date, category, amount, created_at, updated_at)
  select gen_random_uuid(), biz_a, current_date, 'other', 10, now(), now() from rls_test.ids$$, 'B inserts A expense');

-- 4. B cannot update or delete A's rows -------------------------------------
do $$
declare t text;
begin
  foreach t in array array['products','product_variants','customers','customer_addresses',
    'orders','order_items','payments','message_templates','message_log','expenses','ingredients','recipe_lines'] loop
    perform rls_test.must_count(
      format('with u as (update %I set updated_at = now() where business_id = (select biz_a from rls_test.ids) returning 1)
              select count(*) from u', t),
      0, 'B updates A''s ' || t);
    perform rls_test.must_fail(
      format('delete from %I where business_id = (select biz_a from rls_test.ids)', t),
      'B deletes A''s ' || t);
  end loop;
end $$;
select rls_test.must_count(
  $$with u as (update businesses set name = 'hacked' where id = (select biz_a from rls_test.ids) returning 1)
    select count(*) from u$$, 0, 'B renames A''s business');

-- 5. Cross-business references and business_id moves are rejected ---------
select rls_test.must_fail($$insert into orders (id, business_id, order_number, customer_id, source, created_at, updated_at)
  select gen_random_uuid(), biz_b, 1, 'a0000000-0000-4000-8000-000000000301', 'manual', now(), now() from rls_test.ids$$,
  'B order pointing at A customer');
select rls_test.must_fail($$insert into customers (id, business_id, name, created_at, updated_at)
  values ('b0000000-0000-4000-8000-000000000301', (select biz_b from rls_test.ids), 'Bilal', now(), now());
  insert into customer_addresses (id, business_id, customer_id, address_text, created_at, updated_at)
  select gen_random_uuid(), biz_b, 'a0000000-0000-4000-8000-000000000301', 'x', now(), now() from rls_test.ids$$,
  'B address on A customer');
insert into orders (id, business_id, order_number, source, created_at, updated_at)
  select 'b0000000-0000-4000-8000-000000000501', biz_b, 1, 'manual', now(), now() from rls_test.ids;
select rls_test.must_fail($$insert into order_items (id, business_id, order_id, product_id, item_name, quantity, unit_price, line_total, created_at, updated_at)
  select gen_random_uuid(), biz_b, 'b0000000-0000-4000-8000-000000000501', 'a0000000-0000-4000-8000-000000000101',
         'x', 1, 1, 1, now(), now() from rls_test.ids$$, 'B item pointing at A product');
select rls_test.must_fail($$insert into payments (id, business_id, order_id, amount, method, kind, paid_at, created_at, updated_at)
  select gen_random_uuid(), biz_b, 'a0000000-0000-4000-8000-000000000501', 1, 'cash', 'partial', now(), now(), now() from rls_test.ids$$,
  'B payment on A order');
select rls_test.must_fail($$insert into message_log (id, business_id, order_id, opened_at, created_at, updated_at)
  select gen_random_uuid(), biz_b, 'a0000000-0000-4000-8000-000000000501', now(), now(), now() from rls_test.ids$$,
  'B message log on A order');
select rls_test.act_as(user_a) from rls_test.ids;
select rls_test.must_fail($$update products set business_id = (select biz_b from rls_test.ids)
  where id = 'a0000000-0000-4000-8000-000000000101'$$, 'A moves product to B');

-- 6. Owner limits: no hard deletes, no quota edits, no server-only tables --
select rls_test.must_fail($$delete from products where id = 'a0000000-0000-4000-8000-000000000101'$$,
  'A hard-deletes own product');
select rls_test.must_fail($$update businesses set ai_daily_quota = 999 where id = (select biz_a from rls_test.ids)$$,
  'A raises own AI quota');
select rls_test.must_count($$with u as (update businesses set name = 'A Bakes 2', updated_at = now()
  where id = (select biz_a from rls_test.ids) returning 1) select count(*) from u$$, 1, 'A renames own business');
select rls_test.must_fail('select count(*) from ai_usage', 'A reads ai_usage');
select rls_test.must_fail('select count(*) from ai_parse_log', 'A reads ai_parse_log');
select rls_test.must_fail($$select * from public.use_ai_quota((select biz_a from rls_test.ids), current_date)$$,
  'A bumps own AI quota counter');

-- 6b. Order page (WEB-01): slug via RPC only, page switches by the owner,
-- order_requests read-only, server-only tables closed --------------------
select rls_test.must_count($$select count(*) from (select public.set_public_slug('bia-bakes') as r) x where r is null$$,
  1, 'A sets own slug');
select rls_test.must_count($$select count(*) from (select public.check_public_slug('admin') as r) x where r = 'reserved'$$,
  1, 'reserved slug refused');
select rls_test.must_count($$select count(*) from (select public.check_public_slug('Bad Slug!') as r) x where r = 'invalid'$$,
  1, 'malformed slug refused');
select rls_test.must_fail($$update businesses set public_slug = 'sneaky' where id = (select biz_a from rls_test.ids)$$,
  'A sets slug without the RPC');
select rls_test.must_count($$with u as (update businesses set page_enabled = true, updated_at = now()
  where id = (select biz_a from rls_test.ids) returning 1) select count(*) from u$$, 1, 'A turns on own page');
select rls_test.must_fail($$insert into order_requests (business_id, request_number, customer_name, customer_phone,
  delivery_type, delivery_date, items, priced, status_token_hash, consent_at)
  select biz_a, 1, 'X', '+923001234567', 'pickup', current_date, '[]', '{}', 'h', now() from rls_test.ids$$,
  'A inserts an order request');
select rls_test.must_count('select count(*) from order_requests', 0, 'A reads own (empty) order requests');
select rls_test.must_fail('select count(*) from rate_limits', 'A reads rate_limits');
select rls_test.must_fail('select count(*) from slug_holds', 'A reads slug_holds');
-- Changing the slug keeps the old one held for 30 days.
select rls_test.must_count($$select count(*) from (select public.set_public_slug('bia-bakes-2') as r) x where r is null$$,
  1, 'A changes own slug');
select rls_test.act_as(user_b) from rls_test.ids;
select rls_test.must_count($$select count(*) from (select public.set_public_slug('bia-bakes-2') as r) x where r = 'taken'$$,
  1, 'B takes A''s slug');
select rls_test.must_count($$select count(*) from (select public.set_public_slug('bia-bakes') as r) x where r = 'taken'$$,
  1, 'B takes A''s held old slug');
select rls_test.act_as(user_a) from rls_test.ids;

-- 7. Last-write-wins and pull cursor ----------------------------------------
select rls_test.must_count($$with u as (update products set name = 'Stale', updated_at = now() - interval '1 day'
  where id = 'a0000000-0000-4000-8000-000000000101' returning name) select count(*) from u where name = 'Stale'$$,
  0, 'older write is ignored (LWW)');
select rls_test.must_count($$select count(*) from products where name = 'Cake'$$, 1, 'row unchanged after stale write');

-- 8. Anonymous gets nothing --------------------------------------------------
select rls_test.act_as(null);
select rls_test.must_fail('select count(*) from products', 'anon reads products');
select rls_test.must_fail('select count(*) from businesses', 'anon reads businesses');
select rls_test.must_fail('select count(*) from orders', 'anon reads orders');
select rls_test.must_fail($$select public.create_business(gen_random_uuid(), 'Anon', 'other')$$,
  'anon creates a business');
select rls_test.must_fail('select count(*) from order_requests', 'anon reads order_requests');
select rls_test.must_fail('select count(*) from rate_limits', 'anon reads rate_limits');
select rls_test.must_fail('select count(*) from slug_holds', 'anon reads slug_holds');
select rls_test.must_fail($$select public.check_public_slug('x-y-z')$$, 'anon checks a slug');
select rls_test.must_fail($$select public.set_public_slug('x-y-z')$$, 'anon sets a slug');

-- 9. Storage path isolation --------------------------------------------------
select rls_test.act_as(user_a) from rls_test.ids;
insert into storage.objects (bucket_id, name)
  select 'payment-proofs', biz_a || '/a0000000-0000-4000-8000-000000000701.jpg' from rls_test.ids;
select rls_test.must_count($$select count(*) from storage.objects where bucket_id = 'payment-proofs'$$, 1,
  'A sees own proof');
select rls_test.must_fail($$insert into storage.objects (bucket_id, name)
  select 'payment-proofs', biz_b || '/a0000000-0000-4000-8000-000000000702.jpg' from rls_test.ids$$,
  'A uploads into B''s folder');
select rls_test.must_fail($$insert into storage.objects (bucket_id, name)
  values ('payment-proofs', 'not-a-uuid/x.jpg')$$, 'malformed proof path');
select rls_test.act_as(user_b) from rls_test.ids;
select rls_test.must_count($$select count(*) from storage.objects where bucket_id = 'payment-proofs'$$, 0,
  'B cannot see A''s proof');
-- Deletes (SYNC-04): B's delete matches nothing of A's; A can delete its own.
select set_config('storage.allow_delete_query', 'true', true);
delete from storage.objects where bucket_id = 'payment-proofs';
select rls_test.act_as(user_a) from rls_test.ids;
select rls_test.must_count($$select count(*) from storage.objects where bucket_id = 'payment-proofs'$$, 1,
  'B could not delete A''s proof');
delete from storage.objects where bucket_id = 'payment-proofs';
select rls_test.must_count($$select count(*) from storage.objects where bucket_id = 'payment-proofs'$$, 0,
  'A deletes own proof');
insert into storage.objects (bucket_id, name)
  select 'payment-proofs', biz_a || '/a0000000-0000-4000-8000-000000000701.jpg' from rls_test.ids;
select rls_test.act_as(user_b) from rls_test.ids;
select rls_test.act_as(null);
select rls_test.must_count($$select count(*) from storage.objects where bucket_id = 'payment-proofs'$$, 0,
  'anon lists proofs');

-- 10. AI quota counter (AI-02): atomic, per business and day --------------
select rls_test.as_admin();
select rls_test.must_count($$select used from public.use_ai_quota((select biz_a from rls_test.ids), '2026-10-19')$$,
  1, 'first AI call of the day counts 1');
select rls_test.must_count($$select used from public.use_ai_quota((select biz_a from rls_test.ids), '2026-10-19')$$,
  2, 'second AI call counts 2');
select rls_test.must_count($$select used from public.use_ai_quota((select biz_a from rls_test.ids), '2026-10-20')$$,
  1, 'a new day starts again');
select rls_test.must_count($$select used from public.use_ai_quota((select biz_b from rls_test.ids), '2026-10-19')$$,
  1, 'other business counts separately');
select rls_test.must_count($$select quota from public.use_ai_quota((select biz_a from rls_test.ids), '2026-10-21')$$,
  60, 'returns the business quota');

-- 12. Duplicate transaction IDs (PSEC-01): same normalisation as the app --
select rls_test.as_admin();
select rls_test.must_count($$select count(*) from (values
    ('TX-123', 'TX123'), ('tx 123', 'TX123'), (' Tx123 ', 'TX123'),
    ('tx' || chr(9) || '12-3' || chr(10), 'TX123'), ('53941835885', '53941835885')) v(raw, norm)
  where upper(regexp_replace(coalesce(raw, ''), '[ \t\r\n-]', '', 'g')) <> norm$$,
  0, 'normalisation matches the app vectors');
select rls_test.act_as(user_a) from rls_test.ids;
update payments set transaction_ref = 'TX-123' where id = 'a0000000-0000-4000-8000-000000000701';
select rls_test.must_fail($$insert into payments (id, business_id, order_id, amount, method, kind, transaction_ref, paid_at, created_at, updated_at)
  values ('a0000000-0000-4000-8000-000000000702', (select biz_a from rls_test.ids),
          'a0000000-0000-4000-8000-000000000501', 500, 'jazzcash', 'partial', 'tx 123', now(), now(), now())$$,
  'second payment with the same transaction ID');
select rls_test.as_admin();
select rls_test.must_fail($$insert into payments (id, business_id, order_id, amount, method, kind, transaction_ref, paid_at, created_at, updated_at)
  values ('a0000000-0000-4000-8000-000000000703', (select biz_a from rls_test.ids),
          'a0000000-0000-4000-8000-000000000501', 500, 'jazzcash', 'partial', 'TX123', now(), now(), now())$$,
  'not even the service role can save a duplicate');
select rls_test.must_count($$select count(*) from payments where transaction_ref_norm = 'TX123'$$,
  1, 'only the first payment kept');

-- 11. Retention (REL-02, SEC §9): purge after 90 / 30 days, server-only ---
select rls_test.act_as(user_a) from rls_test.ids;
select rls_test.must_fail($$select public.purge_expired()$$, 'seller runs the purge');
select rls_test.as_admin();
insert into customers (id, business_id, name, created_at, updated_at, deleted_at)
  values ('b0000000-0000-4000-8000-000000000391', (select biz_b from rls_test.ids), 'Old', now(), now(), now() - interval '91 days'),
         ('b0000000-0000-4000-8000-000000000389', (select biz_b from rls_test.ids), 'Recent', now(), now(), now() - interval '89 days');
insert into ai_parse_log (business_id, input_type, model, latency_ms, status, created_at)
  values ((select biz_b from rls_test.ids), 'text', 'test', 1, 'ok', now() - interval '31 days'),
         ((select biz_b from rls_test.ids), 'text', 'test', 1, 'ok', now() - interval '1 day');
select public.purge_expired();
select rls_test.must_count($$select count(*) from customers where id = 'b0000000-0000-4000-8000-000000000391'$$,
  0, 'deleted 91 days ago is purged');
select rls_test.must_count($$select count(*) from customers where id = 'b0000000-0000-4000-8000-000000000389'$$,
  1, 'deleted 89 days ago is kept');
select rls_test.must_count($$select count(*) from customers where id = 'a0000000-0000-4000-8000-000000000301'$$,
  1, 'live rows are never purged');
select rls_test.must_count($$select count(*) from ai_parse_log where business_id = (select biz_b from rls_test.ids)$$,
  1, 'AI log older than 30 days is purged');
select rls_test.must_count($$select count(*) from cron.job where jobname = 'parchi-purge-expired'$$,
  1, 'daily purge job scheduled');

select rls_test.as_admin();
select 'ALL SECURITY TESTS PASSED' as result;
rollback;
