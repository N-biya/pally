-- AI-02: atomic daily AI quota (SEC §5 Quota). One call = one parse: the
-- counter is bumped first, then compared with the business's quota, so
-- concurrent requests can't both slip under the limit. Service role only.
create or replace function public.use_ai_quota(p_business uuid, p_day date)
returns table (used int, quota int)
language sql
set search_path = ''
as $$
  with bumped as (
    insert into public.ai_usage as u (business_id, day, count)
    values (p_business, p_day, 1)
    on conflict (business_id, day) do update set count = u.count + 1
    returning u.count
  )
  select bumped.count, b.ai_daily_quota
  from bumped, public.businesses b
  where b.id = p_business;
$$;

revoke all on function public.use_ai_quota(uuid, date)
  from public, anon, authenticated;
grant execute on function public.use_ai_quota(uuid, date) to service_role;
