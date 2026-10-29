-- GROW-03: default win-back copy ("we miss you", no order facts), seeded
-- for new businesses and added to every existing one. Keep in step with
-- app/lib/features/messages/domain/default_templates.dart (a test checks).

create or replace function public.default_message_templates()
returns table (kind public.template_kind, language text, title text, body text)
language sql immutable
set search_path = public
as $$
  values
  ('confirmation'::public.template_kind, 'en', E'Order confirmed',
   E'Hi {customer_name}! Your order of {items_short} is confirmed ✅\nDelivery: {delivery_date}, {delivery_time}\nTotal: {total}\nThank you, {business_name}'),
  ('confirmation'::public.template_kind, 'ur_roman', E'Order confirm',
   E'Assalam o alaikum {customer_name}! Aap ka {items_short} ka order confirm ho gaya hai ✅\nDelivery: {delivery_date}, {delivery_time}\nTotal: {total}\nShukriya, {business_name}'),
  ('confirmation'::public.template_kind, 'ur', E'آرڈر کنفرم',
   E'السلام علیکم {customer_name}! آپ کا {items_short} کا آرڈر کنفرم ہو گیا ہے ✅\nڈیلیوری: {delivery_date}، {delivery_time}\nٹوٹل: {total}\nشکریہ، {business_name}'),
  ('ask_missing_info'::public.template_kind, 'en', E'Ask for details',
   E'Hi {customer_name}, thanks for your order! Could you please share the delivery address and a time that suits you?'),
  ('ask_missing_info'::public.template_kind, 'ur_roman', E'Details poochain',
   E'{customer_name}, order ka shukriya! Please delivery ka address aur time bata dein?'),
  ('ask_missing_info'::public.template_kind, 'ur', E'تفصیل پوچھیں',
   E'{customer_name}، آرڈر کا شکریہ! براہِ مہربانی ڈیلیوری کا پتہ اور وقت بتا دیں؟'),
  ('payment_reminder'::public.template_kind, 'en', E'Payment reminder',
   E'Hi {customer_name}, a gentle reminder for your order of {items_short}: total {total}, paid {paid}, remaining {balance}. Thank you!'),
  ('payment_reminder'::public.template_kind, 'ur_roman', E'Payment yaad dehani',
   E'{customer_name}, aap ke {items_short} ke order ki yaad dehani: total {total}, ada {paid}, baqi {balance}. Shukriya!'),
  ('payment_reminder'::public.template_kind, 'ur', E'ادائیگی کی یاد دہانی',
   E'{customer_name}، آپ کے {items_short} کے آرڈر کی یاد دہانی: ٹوٹل {total}، ادا شدہ {paid}، باقی {balance}۔ شکریہ!'),
  ('ready'::public.template_kind, 'en', E'Order ready',
   E'Good news {customer_name}! Your order of {items_short} is ready 🎉'),
  ('ready'::public.template_kind, 'ur_roman', E'Order tayyar',
   E'Khushkhabri {customer_name}! Aap ka {items_short} ka order tayyar hai 🎉'),
  ('ready'::public.template_kind, 'ur', E'آرڈر تیار',
   E'خوشخبری {customer_name}! آپ کا {items_short} کا آرڈر تیار ہے 🎉'),
  ('out_for_delivery'::public.template_kind, 'en', E'On the way',
   E'{customer_name}, your order of {items_short} is on the way to {address} 🛵'),
  ('out_for_delivery'::public.template_kind, 'ur_roman', E'Raste mein',
   E'{customer_name}, aap ka {items_short} ka order raste mein hai: {address} 🛵'),
  ('out_for_delivery'::public.template_kind, 'ur', E'راستے میں',
   E'{customer_name}، آپ کا {items_short} کا آرڈر راستے میں ہے: {address} 🛵'),
  ('thank_you'::public.template_kind, 'en', E'Thank you',
   E'Thank you for ordering from {business_name}, {customer_name}! We''d love to hear how it was ⭐'),
  ('thank_you'::public.template_kind, 'ur_roman', E'Shukriya',
   E'{customer_name}, {business_name} se order karne ka shukriya! Batayein kaisa laga ⭐'),
  ('thank_you'::public.template_kind, 'ur', E'شکریہ',
   E'{customer_name}، {business_name} سے آرڈر کرنے کا شکریہ! بتائیں کیسا لگا ⭐'),
  ('win_back'::public.template_kind, 'en', E'Come back',
   E'Hi {customer_name}! It''s been a while 😊 We''d love to have you back — just reply here to order.\n{business_name}'),
  ('win_back'::public.template_kind, 'ur_roman', E'Dobara order',
   E'Assalam o alaikum {customer_name}! Kaafi din ho gaye 😊 Dobara order karna ho to yahin reply kar dein.\n{business_name}'),
  ('win_back'::public.template_kind, 'ur', E'دوبارہ آرڈر',
   E'السلام علیکم {customer_name}! کافی دن ہو گئے 😊 دوبارہ آرڈر کرنا ہو تو یہیں جواب دے دیں۔\n{business_name}');
$$;

revoke all on function public.default_message_templates() from public, anon, authenticated;

insert into public.message_templates
  (id, business_id, kind, language, title, body, is_default, created_at, updated_at)
select gen_random_uuid(), b.id, d.kind, d.language, d.title, d.body, true, now(), now()
from public.businesses b
cross join public.default_message_templates() d
where d.kind = 'win_back'
  and not exists (
    select 1 from public.message_templates m
    where m.business_id = b.id and m.kind = 'win_back' and m.language = d.language
  );
