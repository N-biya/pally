-- BE-05: payment proof storage (SEC §4). Private bucket, 1 MB, JPEG/WebP.
-- Path convention: {business_id}/{payment_id}.jpg — the first folder is the
-- tenant and is checked against membership.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('payment-proofs', 'payment-proofs', false, 1048576,
        array['image/jpeg', 'image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- True when `name` is "{uuid}/{uuid}.jpg|.jpeg|.webp" and the caller is a
-- member of the business in the first folder. A malformed path is denied
-- rather than raising a uuid cast error.
create or replace function public.can_access_proof(object_name text)
returns boolean
language sql stable security definer
set search_path = public
as $$
  -- CASE guarantees the cast only runs on a well-formed path.
  select case
    when object_name ~* '^[0-9a-f-]{36}/[0-9a-f-]{36}\.(jpe?g|webp)$'
      then public.is_member(split_part(object_name, '/', 1)::uuid)
    else false
  end;
$$;

revoke all on function public.can_access_proof(text) from public, anon;
grant execute on function public.can_access_proof(text) to authenticated;

create policy "members read proofs" on storage.objects
  for select to authenticated
  using (bucket_id = 'payment-proofs' and public.can_access_proof(name));

create policy "members upload proofs" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'payment-proofs' and public.can_access_proof(name));

create policy "members replace proofs" on storage.objects
  for update to authenticated
  using (bucket_id = 'payment-proofs' and public.can_access_proof(name))
  with check (bucket_id = 'payment-proofs' and public.can_access_proof(name));

-- No delete policy: proofs are removed only by the delete-account function.
