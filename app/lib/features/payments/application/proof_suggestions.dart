import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';

/// Orders a shared payment screenshot may be for (PAY-04, PRD PAY-6):
/// open balances only; the customer's name appearing in the screenshot
/// first, then an amount equal to the balance, then the nearest delivery
/// date to [now].
List<OrderEntry> suggestOrdersForProof(
  List<OrderEntry> all, {
  required String ocrText,
  required DateTime now,
  int? amountPaisa,
  int limit = 10,
}) {
  final text = ocrText.toLowerCase();
  final today = karachiDay(now);
  int due(OrderEntry e) =>
      balance(totalPaisa: e.order.totalPaisa, paidPaisa: e.view.paidPaisa);
  bool named(OrderEntry e) {
    final name = e.customerName.trim().toLowerCase();
    if (name.length < 3) return false;
    return text.contains(name) ||
        name
            .split(RegExp(r'\s+'))
            .where((w) => w.length >= 3)
            .any(text.contains);
  }

  int distance(OrderEntry e) {
    final d = e.order.deliveryDate;
    return d == null ? 9999 : karachiDay(d).difference(today).inDays.abs();
  }

  final open = [
    for (final e in all)
      if (e.order.status != OrderStatus.cancelled && due(e) > 0) e,
  ];
  int rank(OrderEntry e) =>
      (named(e) ? 0 : 2) +
      (amountPaisa != null && due(e) == amountPaisa ? 0 : 1);
  open.sort((a, b) {
    final r = rank(a).compareTo(rank(b));
    return r != 0 ? r : distance(a).compareTo(distance(b));
  });
  return open.take(limit).toList();
}
