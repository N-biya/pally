-- BE-04: onboarding RPC (SEC §3, PRD ACC-2, MSG-1..3). The only way to
-- create a business: inserts the business, the owner membership and the
-- default templates atomically. Returns the business row.

create or replace function public.create_business(
  p_id uuid,
  p_name text,
  p_type public.business_type,
  p_owner_name text default null,
  p_whatsapp_phone text default null
)
returns public.businesses
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  biz public.businesses;
  clean_name text := btrim(p_name);
  clean_owner text := nullif(btrim(coalesce(p_owner_name, '')), '');
begin
  if uid is null then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if exists (select 1 from business_members where user_id = uid) then
    raise exception 'user already has a business' using errcode = '23505';
  end if;
  if p_id is null or p_type is null then
    raise exception 'id and type are required' using errcode = '22023';
  end if;
  if clean_name is null or char_length(clean_name) not between 1 and 80 then
    raise exception 'name must be 1-80 characters' using errcode = '22023';
  end if;
  if clean_owner is not null and char_length(clean_owner) > 80 then
    raise exception 'owner name too long' using errcode = '22023';
  end if;
  if p_whatsapp_phone is not null and p_whatsapp_phone !~ '^\+[1-9][0-9]{7,14}$' then
    raise exception 'whatsapp phone must be E.164' using errcode = '22023';
  end if;

  insert into businesses (id, name, type, owner_name, whatsapp_phone)
  values (p_id, clean_name, p_type, clean_owner, p_whatsapp_phone)
  returning * into biz;

  insert into business_members (business_id, user_id, role)
  values (biz.id, uid, 'owner');

  insert into message_templates
    (id, business_id, kind, language, title, body, is_default, created_at, updated_at)
  select gen_random_uuid(), biz.id, d.kind, d.language, d.title, d.body, true, now(), now()
  from public.default_message_templates() d;

  return biz;
end $$;

revoke all on function public.create_business(uuid, text, public.business_type, text, text)
  from public, anon;
grant execute on function public.create_business(uuid, text, public.business_type, text, text)
  to authenticated;

-- Default template copy (MSG-3): short and friendly. Placeholders (MSG-2):
-- {customer_name} {order_number} {items} {delivery_date} {delivery_time}
-- {total} {paid} {balance} {business_name} {address}.
-- Urdu and Roman Urdu need review by a native speaker before launch.
create or replace function public.default_message_templates()
returns table (kind public.template_kind, language text, title text, body text)
language sql immutable
set search_path = public
as $$
  values
  ('confirmation'::public.template_kind, 'en', 'Order confirmed',
   E'Hi {customer_name}! Your order #{order_number} is confirmed ✅\n{items}\nDelivery: {delivery_date}, {delivery_time}\nTotal: {total}\nThank you, {business_name}'),
  ('confirmation', 'ur_roman', 'Order confirm',
   E'Assalam o alaikum {customer_name}! Aap ka order #{order_number} confirm ho gaya hai ✅\n{items}\nDelivery: {delivery_date}, {delivery_time}\nTotal: {total}\nShukriya, {business_name}'),
  ('confirmation', 'ur', 'آرڈر کنفرم',
   E'السلام علیکم {customer_name}! آپ کا آرڈر #{order_number} کنفرم ہو گیا ہے ✅\n{items}\nڈیلیوری: {delivery_date}، {delivery_time}\nٹوٹل: {total}\nشکریہ، {business_name}'),

  ('ask_missing_info', 'en', 'Ask for details',
   'Hi {customer_name}, thanks for your order! Could you please share the delivery address and a time that suits you?'),
  ('ask_missing_info', 'ur_roman', 'Details poochain',
   '{customer_name}, order ka shukriya! Please delivery ka address aur time bata dein?'),
  ('ask_missing_info', 'ur', 'تفصیل پوچھیں',
   '{customer_name}، آرڈر کا شکریہ! براہِ مہربانی ڈیلیوری کا پتہ اور وقت بتا دیں؟'),

  ('payment_reminder', 'en', 'Payment reminder',
   'Hi {customer_name}, a gentle reminder for order #{order_number}: total {total}, paid {paid}, remaining {balance}. Thank you!'),
  ('payment_reminder', 'ur_roman', 'Payment yaad dehani',
   '{customer_name}, order #{order_number} ki yaad dehani: total {total}, ada {paid}, baqi {balance}. Shukriya!'),
  ('payment_reminder', 'ur', 'ادائیگی کی یاد دہانی',
   '{customer_name}، آرڈر #{order_number} کی یاد دہانی: ٹوٹل {total}، ادا شدہ {paid}، باقی {balance}۔ شکریہ!'),

  ('ready', 'en', 'Order ready',
   E'Good news {customer_name}! Your order #{order_number} is ready \U0001F389'),
  ('ready', 'ur_roman', 'Order tayyar',
   E'Khushkhabri {customer_name}! Aap ka order #{order_number} tayyar hai \U0001F389'),
  ('ready', 'ur', 'آرڈر تیار',
   E'خوشخبری {customer_name}! آپ کا آرڈر #{order_number} تیار ہے \U0001F389'),

  ('out_for_delivery', 'en', 'On the way',
   E'{customer_name}, your order #{order_number} is on the way to {address} \U0001F6F5'),
  ('out_for_delivery', 'ur_roman', 'Raste mein',
   E'{customer_name}, aap ka order #{order_number} raste mein hai: {address} \U0001F6F5'),
  ('out_for_delivery', 'ur', 'راستے میں',
   E'{customer_name}، آپ کا آرڈر #{order_number} راستے میں ہے: {address} \U0001F6F5'),

  ('thank_you', 'en', 'Thank you',
   E'Thank you for ordering from {business_name}, {customer_name}! We''d love to hear how it was ⭐'),
  ('thank_you', 'ur_roman', 'Shukriya',
   E'{customer_name}, {business_name} se order karne ka shukriya! Batayein kaisa laga ⭐'),
  ('thank_you', 'ur', 'شکریہ',
   E'{customer_name}، {business_name} سے آرڈر کرنے کا شکریہ! بتائیں کیسا لگا ⭐');
$$;

revoke all on function public.default_message_templates() from public, anon, authenticated;
