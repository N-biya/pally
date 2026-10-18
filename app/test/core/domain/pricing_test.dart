import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/payment.dart';

import '../../helpers/sample_models.dart';

Payment pay(
  int amount, {
  PaymentKind kind = PaymentKind.partial,
  bool deleted = false,
}) => Payment(
  id: 'p$amount$kind',
  businessId: bizId,
  orderId: 'o1',
  amountPaisa: amount,
  method: PaymentMethod.cash,
  kind: kind,
  paidAt: t0,
  createdAt: t0,
  updatedAt: t0,
  deletedAt: deleted ? t1 : null,
);

void main() {
  group('lineTotal', () {
    test('whole quantities', () {
      expect(lineTotal(quantity: 12, unitPricePaisa: 15000), 180000);
      expect(lineTotal(quantity: 1, unitPricePaisa: 0), 0);
    });

    test('decimal quantities without float drift', () {
      expect(lineTotal(quantity: 1.5, unitPricePaisa: 320000), 480000);
      expect(lineTotal(quantity: 0.1, unitPricePaisa: 30), 3);
      expect(lineTotal(quantity: 0.29, unitPricePaisa: 100), 29);
    });

    test('rounds half up to the paisa', () {
      expect(lineTotal(quantity: 0.5, unitPricePaisa: 3), 2); // 1.5 → 2
      expect(lineTotal(quantity: 0.33, unitPricePaisa: 101), 33); // 33.33
      expect(lineTotal(quantity: 0.25, unitPricePaisa: 2), 1); // 0.5 → 1
    });

    test('negative input (defensive) rounds away from zero', () {
      expect(lineTotal(quantity: -0.5, unitPricePaisa: 3), -2);
    });
  });

  group('subtotal and total', () {
    test('subtotal sums lines', () {
      expect(subtotal(const []), 0);
      expect(subtotal(const [480000, 180000]), 660000);
    });

    test('total adds delivery, subtracts discount', () {
      expect(
        orderTotal(
          subtotalPaisa: 660000,
          deliveryChargePaisa: 25000,
          discountPaisa: 10000,
        ),
        675000,
      );
      expect(orderTotal(subtotalPaisa: 5000), 5000);
    });

    test('total never goes below zero', () {
      expect(orderTotal(subtotalPaisa: 5000, discountPaisa: 9000), 0);
    });
  });

  group('paidAmount', () {
    test('sums payments of every non-refund kind', () {
      expect(
        paidAmount([
          pay(100000, kind: PaymentKind.advance),
          pay(50000),
          pay(30000, kind: PaymentKind.finalPayment),
        ]),
        180000,
      );
    });

    test('refunds subtract', () {
      expect(
        paidAmount([pay(200000), pay(50000, kind: PaymentKind.refund)]),
        150000,
      );
    });

    test('deleted payments are ignored', () {
      expect(paidAmount([pay(200000), pay(99999, deleted: true)]), 200000);
    });

    test('empty is zero; refunds alone go negative', () {
      expect(paidAmount(const []), 0);
      expect(paidAmount([pay(1000, kind: PaymentKind.refund)]), -1000);
    });
  });

  test('balance', () {
    expect(balance(totalPaisa: 480000, paidPaisa: 200000), 280000);
    expect(balance(totalPaisa: 480000, paidPaisa: 500000), -20000);
  });

  group('paymentStatus', () {
    PaymentStatus s(int total, int paid) =>
        paymentStatus(totalPaisa: total, paidPaisa: paid);

    test('the four states', () {
      expect(s(480000, 0), PaymentStatus.unpaid);
      expect(s(480000, 200000), PaymentStatus.partial);
      expect(s(480000, 480000), PaymentStatus.paid);
      expect(s(480000, 500000), PaymentStatus.overpaid);
    });

    test('net-negative after refunds is unpaid', () {
      expect(s(480000, -1000), PaymentStatus.unpaid);
    });

    test('zero-total orders', () {
      expect(s(0, 0), PaymentStatus.unpaid);
      expect(s(0, 100), PaymentStatus.overpaid);
    });
  });

  group('customerKhata', () {
    test('sums balances of non-cancelled orders', () {
      expect(
        customerKhata(const [
          (
            status: OrderStatus.delivered,
            totalPaisa: 480000,
            paidPaisa: 200000,
          ),
          (status: OrderStatus.confirmed, totalPaisa: 100000, paidPaisa: 0),
          (status: OrderStatus.cancelled, totalPaisa: 900000, paidPaisa: 0),
        ]),
        380000,
      );
    });

    test('overpayments reduce what is owed', () {
      expect(
        customerKhata(const [
          (
            status: OrderStatus.delivered,
            totalPaisa: 100000,
            paidPaisa: 150000,
          ),
          (status: OrderStatus.ready, totalPaisa: 30000, paidPaisa: 0),
        ]),
        -20000,
      );
    });

    test('no orders or only cancelled → 0', () {
      expect(customerKhata(const []), 0);
      expect(
        customerKhata(const [
          (status: OrderStatus.cancelled, totalPaisa: 5000, paidPaisa: 0),
        ]),
        0,
      );
    });
  });
}
