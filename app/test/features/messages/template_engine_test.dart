import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/features/messages/domain/template_engine.dart';

import '../../helpers/sample_models.dart';

OrderItem item(String name, double qty, {String? variant}) => OrderItem(
  id: name,
  businessId: bizId,
  orderId: 'o1',
  itemName: name,
  variantName: variant,
  quantity: qty,
  unitPricePaisa: 0,
  lineTotalPaisa: 0,
  createdAt: t0,
  updatedAt: t0,
);

final Order order = minimalOrder().copyWith(
  orderNumber: 1024,
  deliveryDate: DateTime.utc(2026, 10, 20),
  windowStart: 16 * 60,
  windowEnd: 18 * 60,
  totalPaisa: 320000,
  addressText: 'House 12, DHA',
);

void main() {
  final full = factsFor(
    order: order,
    items: [
      item('Chocolate cake', 1, variant: '2 lb'),
      item('Cupcakes', 12),
      item('Biryani', 1.5),
    ],
    paidPaisa: 100000,
    customerName: 'Ayesha',
    businessName: "Sana's Bakes",
  );

  test('every placeholder', () {
    const body =
        '{customer_name}|{order_number}|{delivery_date}|{delivery_time}|'
        '{total}|{paid}|{balance}|{business_name}|{address}';
    expect(
      renderTemplate(body, full, language: 'en'),
      "Ayesha|1024|Tue 20 Oct|4–6 pm|Rs 3,200|Rs 1,000|Rs 2,200|Sana's Bakes|House 12, DHA",
    );
  });

  test('{items} is one line per item', () {
    expect(
      renderTemplate('Your order:\n{items}\nThanks', full, language: 'en'),
      'Your order:\n'
      '• 1 × Chocolate cake (2 lb)\n'
      '• 12 × Cupcakes\n'
      '• 1.5 × Biryani\n'
      'Thanks',
    );
  });

  test('missing values render empty, never {raw}; separators tidied', () {
    final none = customerFacts(customerName: 'Ayesha');
    final out = renderTemplate(
      'Hi {customer_name}! Order #{order_number}\n'
      'Delivery: {delivery_date}, {delivery_time}\n'
      'Total: {total}\n{business_name}',
      none,
      language: 'en',
    );
    expect(out, isNot(contains('{')));
    expect(out, contains('Delivery:'));
    expect(out, isNot(contains('Delivery: ,')));
  });

  test('unknown braces are left as written', () {
    expect(
      renderTemplate('Code {abc} for {customer_name}', full, language: 'en'),
      'Code {abc} for Ayesha',
    );
  });

  test('balance never negative; Urdu formats dates in Urdu', () {
    final overpaid = factsFor(
      order: order,
      items: const [],
      paidPaisa: 400000,
    );
    expect(renderTemplate('{balance}', overpaid, language: 'en'), 'Rs 0');
    expect(
      renderTemplate('{delivery_date}', full, language: 'ur'),
      isNot('Tue 20 Oct'),
    );
    expect(
      renderTemplate('{delivery_date}', full, language: 'ur_roman'),
      'Tue 20 Oct',
    );
  });
}
