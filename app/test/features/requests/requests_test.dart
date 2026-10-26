import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/requests/data/order_requests.dart';
import 'package:parchi/features/requests/presentation/requests_screen.dart';

import '../../helpers/pump_widget.dart';

final wire = <String, dynamic>{
  'id': 'r1',
  'request_number': 12,
  'customer_name': 'Sana',
  'customer_phone': '+923001234567',
  'delivery_type': 'delivery',
  'delivery_date': '2026-10-28',
  'window_start': '16:00:00',
  'window_end': null,
  'address_text': 'House 12, DHA',
  'customer_note': null,
  'claimed_amount': '1000.00',
  'proof_path': 'b/r/p.jpg',
  'priced': {
    'lines': [
      {
        'productId': 'p1',
        'variantId': null,
        'name': 'Brownies',
        'variantName': null,
        'qty': 2,
        'unitPaisa': 120000,
        'linePaisa': 240000,
        'note': null,
      },
    ],
    'subtotalPaisa': 240000,
    'deliveryPaisa': 20000,
    'totalPaisa': 260000,
  },
};

void main() {
  test('request parses from the server row', () {
    final r = requestFromWire(wire);
    expect(r.number, 12);
    expect(r.deliveryType, DeliveryType.delivery);
    expect(r.deliveryDate, DateTime.utc(2026, 10, 28));
    expect(r.windowStart, 16 * 60);
    expect(r.claimedPaisa, 100000);
    expect(r.lines.single.unitPaisa, 120000);
    expect(r.totalPaisa, 260000);
  });

  testWidgets('inbox shows the request with accept and decline', (
    tester,
  ) async {
    await pumpRouted(
      tester,
      const RequestsScreen(),
      overrides: [
        pendingRequestsProvider.overrideWith(
          (ref) async => [requestFromWire(wire)],
        ),
      ],
    );
    expect(find.text('REQUEST #12 · Sana'), findsOneWidget);
    expect(find.text('2 × Brownies'), findsOneWidget);
    expect(find.text('Rs 1,000 claimed · not checked'), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);
  });
}
