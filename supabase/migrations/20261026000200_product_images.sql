-- Product pictures on the order page (ARCH §16.4): a public bucket of
-- catalogue photos only (never proofs), "{business_id}/{product_id}.jpg",
-- written only by members of that business.

alter table public.products add column public_image_path text
  check (public_image_path is null or public_image_path ~* '^[0-9a-f-]{36}/[0-9a-f-]{36}\.jpe?g$');

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('product-images', 'product-images', true, 1048576, array['image/jpeg'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- can_access_proof checks "{uuid}/{uuid}.jpg" and membership of the first
-- folder; the same shape fits product pictures.
create policy "members add product images" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'product-images' and public.can_access_proof(name));
create policy "members replace product images" on storage.objects
  for update to authenticated
  using (bucket_id = 'product-images' and public.can_access_proof(name))
  with check (bucket_id = 'product-images' and public.can_access_proof(name));
create policy "members remove product images" on storage.objects
  for delete to authenticated
  using (bucket_id = 'product-images' and public.can_access_proof(name));
-- Upsert needs to see the existing object.
create policy "members see product images" on storage.objects
  for select to authenticated
  using (bucket_id = 'product-images' and public.can_access_proof(name));
