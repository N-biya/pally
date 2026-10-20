import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';

/// One section of the delivery list (FE §5.13): a delivery window, the
/// deliveries without a time, or pickups.
typedef DeliverySection = ({
  int? start,
  int? end,
  bool anyTime,
  bool pickup,
  List<OrderEntry> orders,
});

/// Amount still to collect on an order (PAY-5): its balance, never below 0.
int toCollect(OrderEntry e) => e.order.status == OrderStatus.cancelled
    ? 0
    : balance(
        totalPaisa: e.order.totalPaisa,
        paidPaisa: e.view.paidPaisa,
      ).clamp(0, 1 << 52);

/// A day's orders as delivery-list sections (DLV-1, DLV-4): deliveries by
/// window (earliest first), then those without a time, then pickups.
/// Cancelled orders are left out; delivered ones stay (ticked) at the end
/// of their section.
List<DeliverySection> deliverySections(List<OrderEntry> day) {
  final byKey = <(int?, int?, bool, bool), List<OrderEntry>>{};
  for (final e in day) {
    final o = e.order;
    if (o.status == OrderStatus.cancelled) continue;
    final pickup = o.deliveryType == DeliveryType.pickup;
    final key = pickup
        ? (null, null, false, true)
        : o.windowStart == null
        ? (null, null, true, false)
        : (o.windowStart, o.windowEnd, false, false);
    (byKey[key] ??= []).add(e);
  }
  int rank((int?, int?, bool, bool) k) => k.$4
      ? 3
      : k.$3
      ? 2
      : 1;
  final keys = byKey.keys.toList()
    ..sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : (a.$1 ?? 0).compareTo(b.$1 ?? 0);
    });
  int byStatus(OrderEntry a, OrderEntry b) {
    final da = a.order.status == OrderStatus.delivered ? 1 : 0;
    final db = b.order.status == OrderStatus.delivered ? 1 : 0;
    if (da != db) return da.compareTo(db);
    final w = (a.order.windowStart ?? 1440).compareTo(
      b.order.windowStart ?? 1440,
    );
    return w != 0 ? w : a.order.orderNumber.compareTo(b.order.orderNumber);
  }

  return [
    for (final k in keys)
      (
        start: k.$1,
        end: k.$2,
        anyTime: k.$3,
        pickup: k.$4,
        orders: byKey[k]!..sort(byStatus),
      ),
  ];
}

/// A maps link for an order: the saved one, else a search for the address.
String? mapsLinkFor(OrderEntry e) {
  final url = e.order.mapsUrl?.trim();
  if (url != null && url.isNotEmpty) return url;
  final address = e.order.addressText?.trim();
  if (address == null || address.isEmpty) return null;
  return Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': address,
  }).toString();
}
