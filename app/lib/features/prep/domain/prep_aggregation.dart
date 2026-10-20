import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';

/// A custom note on one order's item: "#1024 Happy Birthday Ali".
typedef PrepNote = ({int orderNumber, String note});

/// One thing to make: everything ordered of a product + variant (or of a
/// custom item, by name) across the day's orders (PRP-1, PRP-2).
class PrepLine {
  PrepLine({
    required this.key,
    required this.name,
    required this.variantName,
  });

  /// Stable id for the tick-off checklist (`prep_checks.product_key`).
  final String key;
  final String name;
  final String? variantName;
  double quantity = 0;
  final List<PrepNote> notes = [];

  /// Some of it comes from orders not yet confirmed (NEW stamp).
  bool fromNew = false;
}

/// Lines for one delivery window (`start`–`end`, minutes after midnight),
/// for orders without a time (`anyTime`), or for the whole day when not
/// grouped (`start` null, `anyTime` false).
typedef PrepGroup = ({
  int? start,
  int? end,
  bool anyTime,
  List<PrepLine> lines,
});

/// Statuses that still need making (PRP-1); New only when asked.
bool needsPrep(OrderStatus s, {required bool includeNew}) => switch (s) {
  OrderStatus.confirmed || OrderStatus.preparing => true,
  OrderStatus.newOrder => includeNew,
  _ => false,
};

String _normalized(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// The prep list for [orders] (already one day's): grouped by delivery
/// window when [byWindow] (earliest first, "any time" last), lines sorted
/// by name then variant.
List<PrepGroup> aggregatePrep(
  List<OrderView> orders, {
  required bool includeNew,
  required bool byWindow,
}) {
  final groups = <(int?, int?, bool), Map<String, PrepLine>>{};
  for (final v in orders) {
    final o = v.order;
    if (o.deletedAt != null || !needsPrep(o.status, includeNew: includeNew)) {
      continue;
    }
    final groupKey = !byWindow
        ? (null, null, false)
        : o.windowStart == null
        ? (null, null, true)
        : (o.windowStart, o.windowEnd, false);
    final lines = groups[groupKey] ??= {};
    for (final i in v.items) {
      if (i.deletedAt != null) continue;
      final key = i.productId == null
          ? 'custom:${_normalized(i.itemName)}'
          : '${i.productId}:${i.variantId ?? ''}';
      final line = lines[key] ??= PrepLine(
        key: key,
        name: i.itemName,
        variantName: i.variantName,
      );
      line
        ..quantity += i.quantity
        ..fromNew = line.fromNew || o.status == OrderStatus.newOrder;
      final note = i.customNote?.trim();
      if (note != null && note.isNotEmpty) {
        line.notes.add((orderNumber: o.orderNumber, note: note));
      }
    }
  }
  int byLine(PrepLine a, PrepLine b) {
    final n = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return n != 0 ? n : (a.variantName ?? '').compareTo(b.variantName ?? '');
  }

  final keys = groups.keys.toList()
    ..sort((a, b) {
      if (a.$3 != b.$3) return a.$3 ? 1 : -1; // "any time" last
      return (a.$1 ?? 0).compareTo(b.$1 ?? 0);
    });
  return [
    for (final k in keys)
      if (groups[k]!.isNotEmpty)
        (
          start: k.$1,
          end: k.$2,
          anyTime: k.$3,
          lines: [
            for (final l in groups[k]!.values)
              l..notes.sort((a, b) => a.orderNumber.compareTo(b.orderNumber)),
          ]..sort(byLine),
        ),
  ];
}
