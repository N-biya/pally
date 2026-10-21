import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';

/// The placeholders a template may use (PRD MSG-2), in chip order.
const templatePlaceholders = [
  'customer_name',
  'order_number',
  'items',
  'items_short',
  'delivery_date',
  'delivery_time',
  'total',
  'paid',
  'balance',
  'business_name',
  'address',
];

/// What a message can say. Anything unknown stays null and renders empty.
typedef MessageFacts = ({
  String? customerName,
  int? orderNumber,
  List<OrderItem> items,
  DateTime? deliveryDate,
  int? windowStart,
  int? windowEnd,
  int? totalPaisa,
  int? paidPaisa,
  String? businessName,
  String? address,
});

/// Facts for an order message.
MessageFacts factsFor({
  required Order order,
  required List<OrderItem> items,
  required int paidPaisa,
  String? customerName,
  String? businessName,
}) => (
  customerName: customerName,
  orderNumber: order.orderNumber,
  items: items,
  deliveryDate: order.deliveryDate,
  windowStart: order.windowStart,
  windowEnd: order.windowEnd,
  totalPaisa: order.totalPaisa,
  paidPaisa: paidPaisa,
  businessName: businessName,
  address: order.addressText,
);

/// Facts with only a customer (no order yet), e.g. asking for details.
MessageFacts customerFacts({String? customerName, String? businessName}) => (
  customerName: customerName,
  orderNumber: null,
  items: const [],
  deliveryDate: null,
  windowStart: null,
  windowEnd: null,
  totalPaisa: null,
  paidPaisa: null,
  businessName: businessName,
  address: null,
);

/// Template language (`en`, `ur`, `ur_roman`) → formatting locale.
String _locale(String language) => language == 'ur' ? 'ur' : 'en';

final _placeholder = RegExp(r'\{([a-z_]+)\}');

/// Fills [body] (ARCH §8, MSG-01). `{items}` is one line per item
/// ("• 1 × Chocolate cake (2 lb)"), `{items_short}` the same on one line
/// ("1 × Chocolate cake (2 lb), 2 × Brownie") for "your order of …"; money is "Rs 3,200", dates and times
/// follow the template's [language]. A placeholder with no value renders
/// empty (never `{raw}`), and the separator it leaves at a line end is
/// dropped; braces that aren't placeholders are left as written.
String renderTemplate(String body, MessageFacts f, {required String language}) {
  final locale = _locale(language);
  String money(int? paisa) => paisa == null ? '' : formatMoney(paisa);
  final balance = f.totalPaisa == null
      ? null
      : (f.totalPaisa! - (f.paidPaisa ?? 0)).clamp(0, 1 << 52);
  String? value(String name) => switch (name) {
    'customer_name' => f.customerName?.trim() ?? '',
    'order_number' => f.orderNumber?.toString() ?? '',
    'items' => [
      for (final i in f.items)
        if (i.deletedAt == null)
          '• ${formatQuantity(i.quantity)} × ${i.itemName}'
                  '${i.variantName == null ? '' : ' (${i.variantName})'}'
              .trim(),
    ].join('\n'),
    'items_short' => [
      for (final i in f.items)
        if (i.deletedAt == null)
          '${formatQuantity(i.quantity)} × ${i.itemName}'
                  '${i.variantName == null ? '' : ' (${i.variantName})'}'
              .trim(),
    ].join(language == 'ur' ? '، ' : ', '),
    'delivery_date' =>
      f.deliveryDate == null ? '' : formatDate(f.deliveryDate!, locale),
    'delivery_time' =>
      f.windowStart == null
          ? ''
          : formatWindowMinutes(f.windowStart!, f.windowEnd, locale),
    'total' => money(f.totalPaisa),
    'paid' => money(f.totalPaisa == null ? null : f.paidPaisa ?? 0),
    'balance' => money(balance),
    'business_name' => f.businessName?.trim() ?? '',
    'address' => f.address?.trim() ?? '',
    _ => null,
  };
  final filled = body.replaceAllMapped(
    _placeholder,
    (m) => value(m.group(1)!) ?? m.group(0)!,
  );
  // Tidy what empty values leave behind: "Delivery: , " → "Delivery:".
  return [
    for (final line in filled.split('\n'))
      line.replaceAll(RegExp(r'[\s,،]+$'), ''),
  ].join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}
