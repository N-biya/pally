import 'dart:math' as math;

import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/payment.dart';

/// Money rules (ARCH §4.4). Pure functions on integer paisa; never stored
/// as the source of truth, always recomputed.

/// `quantity × unit price`, rounded half-up to the paisa. Quantity has at
/// most 2 decimals (e.g. 1.5 kg); maths is done in integers.
int lineTotal({required double quantity, required int unitPricePaisa}) {
  final hundredths = (quantity * 100).round();
  final product = hundredths * unitPricePaisa;
  final rounded = (product.abs() + 50) ~/ 100;
  return product < 0 ? -rounded : rounded;
}

int subtotal(Iterable<int> lineTotals) =>
    lineTotals.fold(0, (sum, line) => sum + line);

/// `subtotal + delivery − discount`, never below zero.
int orderTotal({
  required int subtotalPaisa,
  int deliveryChargePaisa = 0,
  int discountPaisa = 0,
}) => math.max(0, subtotalPaisa + deliveryChargePaisa - discountPaisa);

/// Money received minus refunds. Deleted (tombstoned) payments don't count.
int paidAmount(Iterable<Payment> payments) {
  var paid = 0;
  for (final p in payments) {
    if (p.deletedAt != null) continue;
    paid += p.kind == PaymentKind.refund ? -p.amountPaisa : p.amountPaisa;
  }
  return paid;
}

/// What the customer still owes (negative when overpaid).
int balance({required int totalPaisa, required int paidPaisa}) =>
    totalPaisa - paidPaisa;

/// `paid ≤ 0 → unpaid`, `< total → partial`, `== total → paid`,
/// `> total → overpaid`.
PaymentStatus paymentStatus({
  required int totalPaisa,
  required int paidPaisa,
}) {
  if (paidPaisa <= 0) return PaymentStatus.unpaid;
  if (paidPaisa < totalPaisa) return PaymentStatus.partial;
  if (paidPaisa == totalPaisa) return PaymentStatus.paid;
  return PaymentStatus.overpaid;
}

/// One order's figures for the khata.
typedef OrderBalanceInput = ({
  OrderStatus status,
  int totalPaisa,
  int paidPaisa,
});

/// Customer khata: sum of balances over the customer's non-cancelled
/// orders. Positive = customer owes the seller.
int customerKhata(Iterable<OrderBalanceInput> orders) => orders
    .where((o) => o.status != OrderStatus.cancelled)
    .fold(
      0,
      (sum, o) =>
          sum + balance(totalPaisa: o.totalPaisa, paidPaisa: o.paidPaisa),
    );
