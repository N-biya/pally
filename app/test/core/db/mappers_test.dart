import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/business_mappers.dart';
import 'package:parchi/core/db/mappers/catalog_mappers.dart';
import 'package:parchi/core/db/mappers/customer_mappers.dart';
import 'package:parchi/core/db/mappers/expense_mappers.dart';
import 'package:parchi/core/db/mappers/order_mappers.dart';
import 'package:parchi/core/db/mappers/payment_messaging_mappers.dart';
import 'package:parchi/core/db/mappers/recipe_mappers.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/sync/wire.dart';

import '../../helpers/sample_models.dart';

void main() {
  group('wire money (paisa <-> numeric)', () {
    test('round-trips exactly', () {
      for (final p in [0, 1, 5, 99, 100, 320050, 99999999, -20000, -5]) {
        expect(paisaFromWire(paisaToWire(p)), p, reason: '$p');
      }
    });

    test('formats with two decimals', () {
      expect(paisaToWire(320050), '3200.50');
      expect(paisaToWire(5), '0.05');
      expect(paisaToWire(-20000), '-200.00');
    });

    test('reads strings and JSON numbers without float error', () {
      expect(paisaFromWire('1234.5'), 123450);
      expect(paisaFromWire(1234.5), 123450);
      expect(paisaFromWire(1234), 123400);
      expect(paisaFromWire(0.29), 29);
      expect(paisaFromWire(1.1), 110);
    });

    test('rejects more than two decimals and junk', () {
      expect(() => paisaFromWire('1.234'), throwsFormatException);
      expect(() => paisaFromWire('abc'), throwsFormatException);
      expect(() => paisaFromWire(null), throwsFormatException);
    });
  });

  group('wire dates, times, quantities', () {
    test('date and time', () {
      expect(dateToWire(DateTime.utc(2026, 1, 5)), '2026-01-05');
      expect(dateFromWire('2026-01-05'), DateTime.utc(2026, 1, 5));
      expect(timeToWire(16 * 60 + 5), '16:05:00');
      expect(timeFromWire('16:05:00'), 965);
    });

    test('timestamps are UTC', () {
      final local = DateTime.parse('2026-10-17T14:00:00+05:00');
      expect(timestampToWire(local), '2026-10-17T09:00:00.000Z');
      expect(timestampFromWire('2026-10-17T14:00:00+05:00').isUtc, isTrue);
    });

    test('quantities keep 2 dp', () {
      expect(quantityToWire(0.5), '0.50');
      expect(quantityFromWire('2.25'), 2.25);
      expect(quantityFromWire(0.1 + 0.2), 0.3);
    });
  });

  group('enums', () {
    final all = <List<DbEnum>>[
      BusinessType.values,
      OrderStatus.values,
      OrderSource.values,
      DeliveryType.values,
      PaymentMethod.values,
      PaymentKind.values,
      TemplateKind.values,
      ProductUnit.values,
      PaymentStatus.values,
      CaptureDraftStatus.values,
      CaptureInputType.values,
      OutboxOp.values,
    ];

    test('db values are unique and round-trip', () {
      for (final values in all) {
        final raw = values.map((v) => v.dbValue).toList();
        expect(raw.toSet().length, raw.length);
        for (final v in values) {
          expect(dbEnumFrom(values, v.dbValue), v);
        }
      }
    });

    test('match the Postgres spellings', () {
      expect(OrderStatus.newOrder.dbValue, 'new');
      expect(OrderStatus.outForDelivery.dbValue, 'out_for_delivery');
      expect(PaymentKind.finalPayment.dbValue, 'final');
      expect(PaymentMethod.bankTransfer.dbValue, 'bank_transfer');
    });

    test('unknown value throws', () {
      expect(
        () => dbEnumFrom(OrderStatus.values, 'lost'),
        throwsFormatException,
      );
    });
  });

  group('row <-> domain <-> wire', () {
    late AppDatabase db;
    setUp(() => db = inMemoryDatabase());
    tearDown(() => db.close());

    Future<void> roundTrip<R extends DataClass, M>(
      TableInfo<Table, R> table,
      M model,
      Insertable<R> Function(M) toRow,
      M Function(R) toDomain,
      Map<String, Object?> Function(M) toWire,
      M Function(Map<String, Object?>) fromWire,
    ) async {
      await db.into(table).insert(toRow(model));
      final back = toDomain(await db.select(table).getSingle());
      expect(back, model, reason: 'drift ${table.actualTableName}');
      // Wire JSON never carries server_updated_at; the server sets it.
      final wire = toWire(model)
        ..['server_updated_at'] = '2026-10-17T10:00:00.001Z';
      expect(fromWire(wire), model, reason: 'wire ${table.actualTableName}');
    }

    test(
      'business',
      () => roundTrip(
        db.businesses,
        fullBusiness(),
        (m) => m.toRow(),
        (r) => r.toDomain(),
        (m) => m.toWire()..['ai_daily_quota'] = 40,
        businessFromWire,
      ),
    );
    test(
      'product',
      () => roundTrip(
        db.products,
        fullProduct().copyWith(imagePath: null),
        (m) => m.toRow(),
        (r) => r.toDomain(),
        (m) => m.toWire(),
        productFromWire,
      ),
    );
    test(
      'variant',
      () => roundTrip(
        db.productVariants,
        fullVariant(),
        (m) => m.toRow(),
        (r) => r.toDomain(),
        (m) => m.toWire(),
        productVariantFromWire,
      ),
    );
    test(
      'customer',
      () => roundTrip(
        db.customers,
        fullCustomer(),
        (m) => m.toRow(),
        (r) => r.toDomain(),
        (m) => m.toWire(),
        customerFromWire,
      ),
    );
    test(
      'address',
      () => roundTrip(
        db.customerAddresses,
        fullAddress(),
        (m) => m.toRow(),
        (r) => r.toDomain(),
        (m) => m.toWire(),
        customerAddressFromWire,
      ),
    );
    test(
      'order',
      () => roundTrip(
        db.orders,
        fullOrder(),
        (m) => m.toRow(),
        (r) => r.toDomain(),
        (m) => m.toWire(),
        (j) => orderFromWire(j, paymentStatus: PaymentStatus.partial),
      ),
    );
    test(
      'order item',
      () => roundTrip(
        db.orderItems,
        fullItem(),
        (m) => m.toRow(),
        (r) => r.toDomain(),
        (m) => m.toWire(),
        orderItemFromWire,
      ),
    );
    test(
      'payment',
      () => roundTrip(
        db.payments,
        fullPayment(),
        (m) => m.toRow(),
        (r) => r.toDomain(),
        (m) => m.toWire(),
        paymentFromWire,
      ),
    );
    test(
      'template',
      () => roundTrip(
        db.messageTemplates,
        fullTemplate(),
        (m) => m.toRow(),
        (r) => r.toDomain(),
        (m) => m.toWire(),
        messageTemplateFromWire,
      ),
    );
    test(
      'message log',
      () => roundTrip(
        db.messageLog,
        fullLog(),
        (m) => m.toRow(),
        (r) => r.toDomain(),
        (m) => m.toWire(),
        messageLogFromWire,
      ),
    );
    test(
      'expense',
      () => roundTrip(
        db.expenses,
        fullExpense(),
        (m) => m.toRow(),
        (r) => r.toDomain(),
        (m) => m.toWire(),
        expenseFromWire,
      ),
    );
    test(
      'ingredient',
      () => roundTrip(
        db.ingredients,
        fullIngredient(),
        (m) => m.toRow(),
        (r) => r.toDomain(),
        (m) => m.toWire(),
        ingredientFromWire,
      ),
    );
    test(
      'recipe line',
      () => roundTrip(
        db.recipeLines,
        fullRecipeLine(),
        (m) => m.toRow(),
        (r) => r.toDomain(),
        (m) => m.toWire(),
        recipeLineFromWire,
      ),
    );

    test('nulls survive both directions', () async {
      final o = minimalOrder();
      await db.into(db.orders).insert(o.toRow());
      expect((await db.select(db.orders).getSingle()).toDomain(), o);
      final wire = o.toWire();
      expect(wire['customer_id'], isNull);
      expect(wire['delivery_date'], isNull);
      expect(wire['window_start'], isNull);
      expect(wire['deleted_at'], isNull);
      expect(orderFromWire(wire), o);
    });

    test('wire JSON uses Postgres names, numerics as strings, no local '
        'fields', () {
      final w = fullOrder().toWire();
      expect(w['total'], '4949.50');
      expect(w['discount'], '100.50');
      expect(w['window_end'], '18:30:00');
      expect(w['delivery_date'], '2026-10-18');
      expect(w['status'], 'out_for_delivery');
      expect(w.containsKey('payment_status'), isFalse);
      expect(w.containsKey('server_updated_at'), isFalse);
      expect(fullProduct().toWire().containsKey('image_path'), isFalse);
    });

    test('timestamps keep milliseconds and UTC through Drift', () async {
      await db.into(db.orders).insert(fullOrder().toRow());
      final back = (await db.select(db.orders).getSingle()).toDomain();
      expect(back.updatedAt, t1);
      expect(back.updatedAt.isUtc, isTrue);
      expect(back.updatedAt.millisecond, 1);
    });
  });
}
