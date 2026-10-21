import 'package:parchi/core/models/enums.dart';

/// A built-in template's original copy.
typedef DefaultTemplate = ({
  TemplateKind kind,
  String language,
  String title,
  String body,
});

/// The copy `create_business` seeds (`default_message_templates()` in
/// supabase/migrations/20261019000300_create_business.sql). Keep the two in
/// step: "Restore defaults" (MSG-04) puts these back offline.
const defaultTemplates = <DefaultTemplate>[
  (
    kind: TemplateKind.confirmation,
    language: 'en',
    title: 'Order confirmed',
    body:
        'Hi {customer_name}! Your order #{order_number} is confirmed ✅\n'
        '{items}\nDelivery: {delivery_date}, {delivery_time}\n'
        'Total: {total}\nThank you, {business_name}',
  ),
  (
    kind: TemplateKind.confirmation,
    language: 'ur_roman',
    title: 'Order confirm',
    body:
        'Assalam o alaikum {customer_name}! Aap ka order #{order_number} '
        'confirm ho gaya hai ✅\n{items}\n'
        'Delivery: {delivery_date}, {delivery_time}\n'
        'Total: {total}\nShukriya, {business_name}',
  ),
  (
    kind: TemplateKind.confirmation,
    language: 'ur',
    title: 'آرڈر کنفرم',
    body:
        'السلام علیکم {customer_name}! آپ کا آرڈر #{order_number} '
        'کنفرم ہو گیا ہے ✅\n{items}\n'
        'ڈیلیوری: {delivery_date}، {delivery_time}\n'
        'ٹوٹل: {total}\nشکریہ، {business_name}',
  ),
  (
    kind: TemplateKind.askMissingInfo,
    language: 'en',
    title: 'Ask for details',
    body:
        'Hi {customer_name}, thanks for your order! Could you please share '
        'the delivery address and a time that suits you?',
  ),
  (
    kind: TemplateKind.askMissingInfo,
    language: 'ur_roman',
    title: 'Details poochain',
    body:
        '{customer_name}, order ka shukriya! Please delivery ka address aur '
        'time bata dein?',
  ),
  (
    kind: TemplateKind.askMissingInfo,
    language: 'ur',
    title: 'تفصیل پوچھیں',
    body:
        '{customer_name}، آرڈر کا شکریہ! براہِ مہربانی ڈیلیوری کا پتہ اور '
        'وقت بتا دیں؟',
  ),
  (
    kind: TemplateKind.paymentReminder,
    language: 'en',
    title: 'Payment reminder',
    body:
        'Hi {customer_name}, a gentle reminder for order #{order_number}: '
        'total {total}, paid {paid}, remaining {balance}. Thank you!',
  ),
  (
    kind: TemplateKind.paymentReminder,
    language: 'ur_roman',
    title: 'Payment yaad dehani',
    body:
        '{customer_name}, order #{order_number} ki yaad dehani: total '
        '{total}, ada {paid}, baqi {balance}. Shukriya!',
  ),
  (
    kind: TemplateKind.paymentReminder,
    language: 'ur',
    title: 'ادائیگی کی یاد دہانی',
    body:
        '{customer_name}، آرڈر #{order_number} کی یاد دہانی: ٹوٹل {total}، '
        'ادا شدہ {paid}، باقی {balance}۔ شکریہ!',
  ),
  (
    kind: TemplateKind.ready,
    language: 'en',
    title: 'Order ready',
    body: 'Good news {customer_name}! Your order #{order_number} is ready 🎉',
  ),
  (
    kind: TemplateKind.ready,
    language: 'ur_roman',
    title: 'Order tayyar',
    body:
        'Khushkhabri {customer_name}! Aap ka order #{order_number} '
        'tayyar hai 🎉',
  ),
  (
    kind: TemplateKind.ready,
    language: 'ur',
    title: 'آرڈر تیار',
    body: 'خوشخبری {customer_name}! آپ کا آرڈر #{order_number} تیار ہے 🎉',
  ),
  (
    kind: TemplateKind.outForDelivery,
    language: 'en',
    title: 'On the way',
    body:
        '{customer_name}, your order #{order_number} is on the way to '
        '{address} 🛵',
  ),
  (
    kind: TemplateKind.outForDelivery,
    language: 'ur_roman',
    title: 'Raste mein',
    body:
        '{customer_name}, aap ka order #{order_number} raste mein hai: '
        '{address} 🛵',
  ),
  (
    kind: TemplateKind.outForDelivery,
    language: 'ur',
    title: 'راستے میں',
    body:
        '{customer_name}، آپ کا آرڈر #{order_number} راستے میں ہے: {address} 🛵',
  ),
  (
    kind: TemplateKind.thankYou,
    language: 'en',
    title: 'Thank you',
    body:
        "Thank you for ordering from {business_name}, {customer_name}! We'd "
        'love to hear how it was ⭐',
  ),
  (
    kind: TemplateKind.thankYou,
    language: 'ur_roman',
    title: 'Shukriya',
    body:
        '{customer_name}, {business_name} se order karne ka shukriya! '
        'Batayein kaisa laga ⭐',
  ),
  (
    kind: TemplateKind.thankYou,
    language: 'ur',
    title: 'شکریہ',
    body:
        '{customer_name}، {business_name} سے آرڈر کرنے کا شکریہ! بتائیں کیسا لگا ⭐',
  ),
];
