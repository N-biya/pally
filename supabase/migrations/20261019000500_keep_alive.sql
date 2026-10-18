-- BE-07: trivial query for the keep-alive function (free projects pause
-- after a week idle). Callable only with the service role.
create or replace function public.keep_alive()
returns int
language sql stable
set search_path = ''
as $$ select 1 $$;

revoke all on function public.keep_alive() from public, anon, authenticated;
grant execute on function public.keep_alive() to service_role;
