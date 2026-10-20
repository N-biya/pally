-- SYNC-04 / SEC §9 retention: deleting a payment deletes its screenshot.
-- Members can already replace a proof (update policy), so deleting one in
-- their own business folder grants nothing new.
create policy "members delete proofs" on storage.objects
  for delete to authenticated
  using (bucket_id = 'payment-proofs' and public.can_access_proof(name));
