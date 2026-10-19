import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/widgets/parchi_slip.dart';

/// An order with what a slip needs: its lines and net amount paid.
typedef OrderView = ({Order order, List<OrderItem> items, int paidPaisa});

/// `1`, `0.5`, `2.25` — no trailing zeros.
String formatQuantity(double q) => q == q.roundToDouble()
    ? '${q.round()}'
    : q.toStringAsFixed(2).replaceAll(RegExp(r'0$'), '');

/// Builds the slip for an order (FE §3.1). [now] decides "overdue": past
/// its window (or day) and not yet delivered or cancelled.
SlipData slipFromOrder(
  OrderView v, {
  required String customerName,
  String? place,
  DateTime? now,
}) {
  final o = v.order;
  final start = _at(o.deliveryDate, o.windowStart);
  final end = _at(o.deliveryDate, o.windowEnd);
  return SlipData(
    orderNumber: o.orderNumber,
    customerName: customerName,
    status: o.status,
    items: [
      for (final i in v.items)
        (
          quantity: formatQuantity(i.quantity),
          name: i.variantName == null
              ? i.itemName
              : '${i.itemName} (${i.variantName})',
        ),
    ],
    deliveryType: o.deliveryType,
    place: place,
    totalPaisa: o.totalPaisa,
    duePaisa: o.status == OrderStatus.cancelled
        ? 0
        : balance(
            totalPaisa: o.totalPaisa,
            paidPaisa: v.paidPaisa,
          ).clamp(0, 1 << 52),
    payment: o.paymentStatus,
    dueStart: start,
    dueEnd: end,
    overdue: isOverdue(o, now ?? DateTime.now()),
  );
}

/// Past its window end (else start, else the end of its day) and not yet
/// delivered or cancelled.
bool isOverdue(Order o, DateTime now) {
  if (o.status == OrderStatus.delivered || o.status == OrderStatus.cancelled) {
    return false;
  }
  final deadline =
      _at(o.deliveryDate, o.windowEnd) ??
      _at(o.deliveryDate, o.windowStart) ??
      o.deliveryDate?.add(const Duration(days: 1, hours: -5)); // day end PKT
  return deadline != null && now.isAfter(deadline);
}

/// Delivery day (a UTC midnight for the Karachi date) + minutes → instant.
/// Karachi is UTC+5 with no DST.
DateTime? _at(DateTime? day, int? minutes) => day == null || minutes == null
    ? null
    : day.add(Duration(minutes: minutes - 5 * 60));
