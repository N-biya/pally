import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/catalog.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/widgets/ai_field.dart';
import 'package:parchi/features/capture/application/review_seed.dart';
import 'package:parchi/features/catalog/application/catalog_list.dart';

import '../../helpers/sample_models.dart';

final cake = Product(
  id: 'cake',
  businessId: bizId,
  name: 'Chocolate cake',
  basePricePaisa: 150000,
  createdAt: t0,
  updatedAt: t0,
);
final cake2lb = ProductVariant(
  id: 'cake-2lb',
  businessId: bizId,
  productId: 'cake',
  name: '2 lb',
  pricePaisa: 320000,
  createdAt: t0,
  updatedAt: t0,
);
final tea = Product(
  id: 'tea',
  businessId: bizId,
  name: 'Tea',
  basePricePaisa: 5000,
  createdAt: t0,
  updatedAt: t0,
);

final List<CatalogEntry> catalog = catalogEntries(
  [cake, tea],
  {
    'cake': [cake2lb],
  },
);

Map<String, Object?> result({
  Map<String, Object?>? customer,
  List<Map<String, Object?>>? items,
  Map<String, Object?>? delivery,
  List<String> missing = const [],
}) => {
  'isOrder': true,
  'customer':
      customer ??
      {'name': 'Ayesha', 'phoneToken': '[[PHONE_1]]', 'confidence': 'high'},
  'items':
      items ??
      [
        {
          'rawText': '2 pound cake',
          'productId': 'cake',
          'variantId': 'cake-2lb',
          'name': 'Chocolate cake',
          'quantity': 1,
          'customNote': 'Happy Birthday',
          'confidence': 'high',
        },
      ],
  'delivery':
      delivery ??
      {
        'type': 'delivery',
        'date': '2026-10-20',
        'windowStart': '16:00',
        'windowEnd': '18:00',
        'addressText': 'House 12, DHA',
        'confidence': {
          'type': 'high',
          'date': 'high',
          'time': 'medium',
          'address': 'high',
        },
      },
  'payment': {'advanceMentioned': true, 'method': 'jazzcash'},
  'notes': 'less sugar',
  'missingFields': missing,
};

void main() {
  late AppDatabase db;
  late CustomerRepository customers;
  setUp(() {
    db = inMemoryDatabase();
    customers = CustomerRepository(db, businessId: bizId);
  });
  tearDown(() => db.close());

  Future<ReviewSeed> seed(Map<String, Object?> r, {String raw = ''}) =>
      seedFromResult(
        result: r,
        rawText: raw,
        catalog: catalog,
        customers: customers,
        business: fullBusiness(),
      );

  test('phone token restores and matches the saved customer', () async {
    await customers.upsert(
      Customer(
        id: 'c1',
        businessId: bizId,
        name: 'Ayesha Khan',
        phone: '+923001234567',
        createdAt: t0,
        updatedAt: t0,
      ),
    );
    final s = await seed(result(), raw: 'cake, 0300 1234567');
    expect(s.form.customer?.id, 'c1');
    expect(s.hints.customer, AiConfidence.high);
    expect(s.hints.suggestions, isEmpty);
  });

  test('no phone match: typed name + phone, fuzzy suggestions', () async {
    await customers.upsert(
      Customer(
        id: 'c2',
        businessId: bizId,
        name: 'Aysha',
        createdAt: t0,
        updatedAt: t0,
      ),
    );
    final s = await seed(result(), raw: 'cake, 0300 1234567');
    expect(s.form.customer, isNull);
    expect(s.form.newCustomerName, 'Ayesha');
    expect(s.form.newCustomerPhone, '300 1234567');
    expect(s.hints.suggestions.single.id, 'c2');
  });

  test('lines priced from the catalog; unmatched kept aside', () async {
    final s = await seed(
      result(
        items: [
          {
            'rawText': '2 pound cake',
            'productId': 'cake',
            'variantId': 'cake-2lb',
            'quantity': 1,
            'confidence': 'high',
          },
          {
            'rawText': 'cake',
            'productId': 'cake',
            'variantId': null,
            'quantity': 2,
            'confidence': 'high',
          },
          {
            'rawText': '3 chai',
            'productId': 'tea',
            'variantId': null,
            'quantity': 3,
            'confidence': 'medium',
          },
          {
            'rawText': 'red velvet slice',
            'productId': null,
            'variantId': null,
            'name': 'Red velvet slice',
            'quantity': 1,
            'confidence': 'low',
          },
        ],
      ),
    );
    expect(s.form.lines.map((l) => l.unitPricePaisa), [320000, 150000, 5000]);
    expect(s.form.lines.first.variantName, '2 lb');
    // Variant not chosen on a product that has variants: needs a look.
    expect(s.hints.lines.map((l) => l.confidence), [
      AiConfidence.high,
      AiConfidence.medium,
      AiConfidence.medium,
    ]);
    expect(s.hints.unmatched.single.name, 'Red velvet slice');
  });

  test('delivery, money defaults, notes and payment hints', () async {
    final s = await seed(result());
    final f = s.form;
    expect(f.deliveryType, DeliveryType.delivery);
    expect(f.date, DateTime.utc(2026, 10, 20));
    expect((f.windowStart, f.windowEnd), (960, 1080));
    expect(f.address, 'House 12, DHA');
    expect(f.deliveryChargePaisa, 25000); // business default
    expect(f.notes, 'less sugar');
    expect(f.lines.single.note, 'Happy Birthday');
    expect(s.hints.time, AiConfidence.medium);
    expect(s.hints.advanceMentioned, isTrue);
    expect(s.hints.advanceMethod, 'jazzcash');
    expect(s.hints.missing, isEmpty);
  });

  test('missing date, time and address are flagged', () async {
    final s = await seed(
      result(
        delivery: {
          'type': 'unknown',
          'date': null,
          'windowStart': null,
          'windowEnd': null,
          'addressText': null,
        },
        missing: ['delivery.windowStart'],
      ),
    );
    expect(s.hints.date, AiConfidence.missing);
    expect(s.hints.time, AiConfidence.missing);
    expect(s.hints.address, AiConfidence.missing);
    expect(s.hints.type, AiConfidence.missing);
    expect(
      s.hints.missing.toSet(),
      {'delivery.date', 'delivery.windowStart', 'delivery.addressText'},
    );
  });
}
