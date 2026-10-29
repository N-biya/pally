import 'package:parchi/core/models/enums.dart';

/// A built-in template's original copy.
typedef DefaultTemplate = ({
  TemplateKind kind,
  String language,
  String title,
  String body,
});

/// The copy the server seeds (`default_message_templates()`, latest in
/// supabase/migrations/20261029000200_win_back_templates.sql). Keep the
/// two in step (a test checks): "Restore defaults" (MSG-04) puts these
/// back offline. Orders are named by what's in them (`{items_short}`),
/// not by number: customers don't know the seller's order numbers.
const defaultTemplates = <DefaultTemplate>[
  (
    kind: TemplateKind.confirmation,
    language: 'en',
    title: 'Order confirmed',
    body:
        'Hi {customer_name}! Your order of {items_short} is confirmed ✅\nDelivery: {delivery_date}, {delivery_time}\nTotal: {total}\nThank you, {business_name}',
  ),
  (
    kind: TemplateKind.confirmation,
    language: 'ur_roman',
    title: 'Order confirm',
    body:
        'Assalam o alaikum {customer_name}! Aap ka {items_short} ka order confirm ho gaya hai ✅\nDelivery: {delivery_date}, {delivery_time}\nTotal: {total}\nShukriya, {business_name}',
  ),
  (
    kind: TemplateKind.confirmation,
    language: 'ur',
    title: 'آرڈر کنفرم',
    body:
        'السلام علیکم {customer_name}! آپ کا {items_short} کا آرڈر کنفرم ہو گیا ہے ✅\nڈیلیوری: {delivery_date}، {delivery_time}\nٹوٹل: {total}\nشکریہ، {business_name}',
  ),
  (
    kind: TemplateKind.askMissingInfo,
    language: 'en',
    title: 'Ask for details',
    body:
        'Hi {customer_name}, thanks for your order! Could you please share the delivery address and a time that suits you?',
  ),
  (
    kind: TemplateKind.askMissingInfo,
    language: 'ur_roman',
    title: 'Details poochain',
    body:
        '{customer_name}, order ka shukriya! Please delivery ka address aur time bata dein?',
  ),
  (
    kind: TemplateKind.askMissingInfo,
    language: 'ur',
    title: 'تفصیل پوچھیں',
    body:
        '{customer_name}، آرڈر کا شکریہ! براہِ مہربانی ڈیلیوری کا پتہ اور وقت بتا دیں؟',
  ),
  (
    kind: TemplateKind.paymentReminder,
    language: 'en',
    title: 'Payment reminder',
    body:
        'Hi {customer_name}, a gentle reminder for your order of {items_short}: total {total}, paid {paid}, remaining {balance}. Thank you!',
  ),
  (
    kind: TemplateKind.paymentReminder,
    language: 'ur_roman',
    title: 'Payment yaad dehani',
    body:
        '{customer_name}, aap ke {items_short} ke order ki yaad dehani: total {total}, ada {paid}, baqi {balance}. Shukriya!',
  ),
  (
    kind: TemplateKind.paymentReminder,
    language: 'ur',
    title: 'ادائیگی کی یاد دہانی',
    body:
        '{customer_name}، آپ کے {items_short} کے آرڈر کی یاد دہانی: ٹوٹل {total}، ادا شدہ {paid}، باقی {balance}۔ شکریہ!',
  ),
  (
    kind: TemplateKind.ready,
    language: 'en',
    title: 'Order ready',
    body: 'Good news {customer_name}! Your order of {items_short} is ready 🎉',
  ),
  (
    kind: TemplateKind.ready,
    language: 'ur_roman',
    title: 'Order tayyar',
    body:
        'Khushkhabri {customer_name}! Aap ka {items_short} ka order tayyar hai 🎉',
  ),
  (
    kind: TemplateKind.ready,
    language: 'ur',
    title: 'آرڈر تیار',
    body: 'خوشخبری {customer_name}! آپ کا {items_short} کا آرڈر تیار ہے 🎉',
  ),
  (
    kind: TemplateKind.outForDelivery,
    language: 'en',
    title: 'On the way',
    body:
        '{customer_name}, your order of {items_short} is on the way to {address} 🛵',
  ),
  (
    kind: TemplateKind.outForDelivery,
    language: 'ur_roman',
    title: 'Raste mein',
    body:
        '{customer_name}, aap ka {items_short} ka order raste mein hai: {address} 🛵',
  ),
  (
    kind: TemplateKind.outForDelivery,
    language: 'ur',
    title: 'راستے میں',
    body:
        '{customer_name}، آپ کا {items_short} کا آرڈر راستے میں ہے: {address} 🛵',
  ),
  (
    kind: TemplateKind.thankYou,
    language: 'en',
    title: 'Thank you',
    body:
        "Thank you for ordering from {business_name}, {customer_name}! We'd love to hear how it was ⭐",
  ),
  (
    kind: TemplateKind.thankYou,
    language: 'ur_roman',
    title: 'Shukriya',
    body:
        '{customer_name}, {business_name} se order karne ka shukriya! Batayein kaisa laga ⭐',
  ),
  (
    kind: TemplateKind.thankYou,
    language: 'ur',
    title: 'شکریہ',
    body:
        '{customer_name}، {business_name} سے آرڈر کرنے کا شکریہ! بتائیں کیسا لگا ⭐',
  ),
  (
    kind: TemplateKind.winBack,
    language: 'en',
    title: 'Come back',
    body:
        "Hi {customer_name}! It's been a while 😊 We'd love to have you back — just reply here to order.\n{business_name}",
  ),
  (
    kind: TemplateKind.winBack,
    language: 'ur_roman',
    title: 'Dobara order',
    body:
        'Assalam o alaikum {customer_name}! Kaafi din ho gaye 😊 Dobara order karna ho to yahin reply kar dein.\n{business_name}',
  ),
  (
    kind: TemplateKind.winBack,
    language: 'ur',
    title: 'دوبارہ آرڈر',
    body:
        'السلام علیکم {customer_name}! کافی دن ہو گئے 😊 دوبارہ آرڈر کرنا ہو تو یہیں جواب دے دیں۔\n{business_name}',
  ),
];
