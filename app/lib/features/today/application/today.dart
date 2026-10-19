import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';

/// The day's non-cancelled orders, by window then number.
List<OrderEntry> ordersForDay(List<OrderEntry> all, DateTime day) =>
    [
      ...?entriesByDay(all)[day],
    ]..sort((a, b) {
      final w = (a.order.windowStart ?? 1440).compareTo(
        b.order.windowStart ?? 1440,
      );
      return w != 0 ? w : a.order.orderNumber.compareTo(b.order.orderNumber);
    });

/// "6 orders · 2 deliveries, first at 11 am · Rs 4,500 to collect".
typedef DayGlance = ({
  int orders,
  int deliveries,
  int? firstDeliveryAt,
  int toCollectPaisa,
});

DayGlance glanceFor(List<OrderEntry> day) {
  final pending = [
    for (final e in day)
      if (e.order.deliveryType == DeliveryType.delivery &&
          e.order.status != OrderStatus.delivered)
        e,
  ];
  final starts = [
    for (final e in pending)
      if (e.order.windowStart != null) e.order.windowStart!,
  ]..sort();
  return (
    orders: day.length,
    deliveries: pending.length,
    firstDeliveryAt: starts.firstOrNull,
    toCollectPaisa: day.fold(
      0,
      (sum, e) =>
          sum +
          balance(
            totalPaisa: e.order.totalPaisa,
            paidPaisa: e.view.paidPaisa,
          ).clamp(0, 1 << 52),
    ),
  );
}

/// "Needs attention" counts (FE §5.4). All zero = section hidden.
typedef Attention = ({int drafts, int overdue, int tomorrowUnconfirmed});

Attention attentionFor(
  List<OrderEntry> all, {
  required int drafts,
  required DateTime now,
}) {
  final tomorrow = karachiDay(now).add(const Duration(days: 1));
  var overdue = 0;
  var unconfirmed = 0;
  for (final e in all) {
    final o = e.order;
    if (isOverdue(o, now)) overdue++;
    if (o.status == OrderStatus.newOrder &&
        o.deliveryDate != null &&
        karachiDay(o.deliveryDate!) == tomorrow) {
      unconfirmed++;
    }
  }
  return (drafts: drafts, overdue: overdue, tomorrowUnconfirmed: unconfirmed);
}

/// A Today section: a preset window, "any time" (window null), or pickup.
typedef WindowGroup = ({
  TimeWindow? window,
  bool pickup,
  List<OrderEntry> entries,
});

/// Deliveries fall into the first preset containing their start time;
/// the rest go under "Any time"; pickups get their own group last.
List<WindowGroup> groupByWindow(
  List<OrderEntry> day,
  List<TimeWindow> presets,
) {
  final byPreset = {for (final w in presets) w: <OrderEntry>[]};
  final anyTime = <OrderEntry>[];
  final pickup = <OrderEntry>[];
  for (final e in day) {
    if (e.order.deliveryType == DeliveryType.pickup) {
      pickup.add(e);
      continue;
    }
    final start = e.order.windowStart;
    final w = start == null
        ? null
        : presets.where((p) => start >= p.start && start < p.end).firstOrNull;
    (w == null ? anyTime : byPreset[w]!).add(e);
  }
  return [
    for (final w in presets)
      if (byPreset[w]!.isNotEmpty)
        (window: w, pickup: false, entries: byPreset[w]!),
    if (anyTime.isNotEmpty) (window: null, pickup: false, entries: anyTime),
    if (pickup.isNotEmpty) (window: null, pickup: true, entries: pickup),
  ];
}

/// Shared captures not yet turned into orders (CAP epic fills these).
final waitingDraftsProvider = StreamProvider<int>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final count = db.captureDrafts.id.count();
  return (db.selectOnly(db.captureDrafts)
        ..addColumns([count])
        ..where(
          db.captureDrafts.status.isNotIn([
            CaptureDraftStatus.discarded.dbValue,
            CaptureDraftStatus.saved.dbValue,
          ]),
        ))
      .watchSingle()
      .map((r) => r.read(count) ?? 0);
});
