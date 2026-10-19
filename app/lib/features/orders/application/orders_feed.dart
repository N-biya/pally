import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/features/customers/domain/fuzzy.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';

/// An order as lists show it.
typedef OrderEntry = ({OrderView view, Customer? customer});

extension OrderEntryX on OrderEntry {
  Order get order => view.order;
  String get customerName => customer?.name ?? '';
}

bool isOpen(OrderStatus s) =>
    s != OrderStatus.delivered && s != OrderStatus.cancelled;

/// Joins orders with their lines, payments and customers in Dart from four
/// whole-table queries (no per-order queries: lists hold thousands).
List<OrderEntry> joinOrders(
  List<Order> orders,
  List<OrderItem> items,
  List<Payment> payments,
  List<Customer> customers,
) {
  final itemsBy = <String, List<OrderItem>>{};
  for (final i in items) {
    (itemsBy[i.orderId] ??= []).add(i);
  }
  for (final l in itemsBy.values) {
    l.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }
  final paysBy = <String, List<Payment>>{};
  for (final p in payments) {
    (paysBy[p.orderId] ??= []).add(p);
  }
  final customerBy = {for (final c in customers) c.id: c};
  return [
    for (final o in orders)
      (
        view: (
          order: o,
          items: itemsBy[o.id] ?? const [],
          paidPaisa: paidAmount(paysBy[o.id] ?? const []),
        ),
        customer: o.customerId == null ? null : customerBy[o.customerId],
      ),
  ];
}

final _ordersProvider = StreamProvider<List<Order>>(
  (ref) => ref.watch(orderRepositoryProvider).watchAll(),
);
final _itemsProvider = StreamProvider<List<OrderItem>>(
  (ref) => ref.watch(orderItemRepositoryProvider).watchAll(),
);
final _paymentsProvider = StreamProvider<List<Payment>>(
  (ref) => ref.watch(paymentRepositoryProvider).watchAll(),
);
final _customersProvider = StreamProvider<List<Customer>>(
  (ref) => ref.watch(customerRepositoryProvider).watchAll(),
);

/// Every live order, joined. Re-emits when any of the four tables change.
final orderEntriesProvider = Provider<AsyncValue<List<OrderEntry>>>((ref) {
  final parts = [
    ref.watch(_ordersProvider),
    ref.watch(_itemsProvider),
    ref.watch(_paymentsProvider),
    ref.watch(_customersProvider),
  ];
  for (final p in parts) {
    if (p case AsyncError(:final error, :final stackTrace)) {
      return AsyncError(error, stackTrace);
    }
  }
  if (parts.any((p) => !p.hasValue)) return const AsyncLoading();
  return AsyncData(
    joinOrders(
      parts[0].requireValue as List<Order>,
      parts[1].requireValue as List<OrderItem>,
      parts[2].requireValue as List<Payment>,
      parts[3].requireValue as List<Customer>,
    ),
  );
});

/// Filter chips + search (FE §5.5).
@immutable
class OrdersFilter {
  const OrdersFilter({
    this.statuses = const {},
    this.unpaidOnly = false,
    this.type,
    this.query = '',
  });

  final Set<OrderStatus> statuses;
  final bool unpaidOnly;
  final DeliveryType? type;
  final String query;

  bool get isEmpty =>
      statuses.isEmpty && !unpaidOnly && type == null && query.trim().isEmpty;

  OrdersFilter copyWith({
    Set<OrderStatus>? statuses,
    bool? unpaidOnly,
    DeliveryType? Function()? type,
    String? query,
  }) => OrdersFilter(
    statuses: statuses ?? this.statuses,
    unpaidOnly: unpaidOnly ?? this.unpaidOnly,
    type: type == null ? this.type : type(),
    query: query ?? this.query,
  );

  bool matches(OrderEntry e) {
    final o = e.order;
    if (statuses.isNotEmpty && !statuses.contains(o.status)) return false;
    if (unpaidOnly &&
        (o.status == OrderStatus.cancelled ||
            balance(totalPaisa: o.totalPaisa, paidPaisa: e.view.paidPaisa) <=
                0)) {
      return false;
    }
    if (type != null && o.deliveryType != type) return false;
    return matchesOrderQuery(e, query);
  }
}

/// Customer name (fuzzy), item name, or `#1024` / `1024`.
bool matchesOrderQuery(OrderEntry e, String query) {
  final q = query.trim();
  if (q.isEmpty) return true;
  final number = RegExp(r'^#?(\d+)$').firstMatch(q);
  if (number != null && '${e.order.orderNumber}'.contains(number[1]!)) {
    return true;
  }
  if (e.customer != null && fuzzyNameMatch(e.customer!.name, q)) return true;
  final folded = foldForSearch(q);
  return e.view.items.any(
    (i) =>
        foldForSearch(i.itemName).contains(folded) ||
        (i.variantName != null &&
            foldForSearch(i.variantName!).contains(folded)),
  );
}

/// Orders sharing a delivery day; `day` null = no date set.
typedef DayGroup = ({DateTime? day, List<OrderEntry> entries, int totalPaisa});

/// Upcoming: open orders, soonest first (past-due ones lead, flagged
/// overdue on their slips). All: every order, latest day first. Undated
/// orders always come last.
List<DayGroup> groupByDay(List<OrderEntry> entries, {required bool upcoming}) {
  final list = [
    for (final e in entries)
      if (!upcoming || isOpen(e.order.status)) e,
  ];
  int byDay(OrderEntry a, OrderEntry b) {
    final da = a.order.deliveryDate;
    final db = b.order.deliveryDate;
    if (da == null || db == null) {
      return da == db ? 0 : (da == null ? 1 : -1);
    }
    final c = upcoming ? da.compareTo(db) : db.compareTo(da);
    if (c != 0) return c;
    final wa = a.order.windowStart ?? 24 * 60;
    final wb = b.order.windowStart ?? 24 * 60;
    if (wa != wb) return wa.compareTo(wb);
    return a.order.orderNumber.compareTo(b.order.orderNumber);
  }

  list.sort(byDay);
  final groups = <DayGroup>[];
  DateTime? day;
  var bucket = <OrderEntry>[];
  var sum = 0;
  void flush() {
    if (bucket.isNotEmpty) {
      groups.add((day: day, entries: bucket, totalPaisa: sum));
    }
  }

  for (final e in list) {
    final d = e.order.deliveryDate == null
        ? null
        : karachiDay(e.order.deliveryDate!);
    if (bucket.isEmpty || d != day) {
      flush();
      day = d;
      bucket = [];
      sum = 0;
    }
    bucket.add(e);
    if (e.order.status != OrderStatus.cancelled) sum += e.order.totalPaisa;
  }
  flush();
  return groups;
}

/// Orders per Karachi day (UTC midnights), cancelled excluded.
Map<DateTime, List<OrderEntry>> entriesByDay(List<OrderEntry> all) {
  final out = <DateTime, List<OrderEntry>>{};
  for (final e in all) {
    final d = e.order.deliveryDate;
    if (d == null || e.order.status == OrderStatus.cancelled) continue;
    (out[karachiDay(d)] ??= []).add(e);
  }
  return out;
}
