-- WEB-06 fix: accepting claims the request on the server *before* the
-- order exists there (orders reach the server later through the phone's
-- outbox), so accepted_order_id can't be a foreign key. The app uses the
-- request's id as the order id, which makes accepting idempotent.
alter table public.order_requests
  drop constraint if exists order_requests_accepted_order_id_fkey;
