import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/models/enums.dart';

/// A product that would go over its daily capacity (PRD CAT-4, ORD-8).
typedef CapacityWarning = ({
  String productId,
  String name,

  /// Already booked by other orders that day, plus this order.
  double total,
  double capacity,
});

/// A line being saved, as far as capacity cares.
typedef CapacityLine = ({String? productId, double quantity});

/// Sums each product's quantity for a day across other non-cancelled
/// orders, adds this order's lines, and reports what exceeds capacity.
class CapacityChecker {
  CapacityChecker(this.db, {required this.businessId});

  final AppDatabase db;
  final String businessId;

  /// Booked quantity per product on [day], ignoring [excludeOrderId] (the
  /// order being edited).
  Future<Map<String, double>> bookedOn(
    DateTime day, {
    String? excludeOrderId,
  }) async {
    final o = db.orders;
    final i = db.orderItems;
    final sum = i.quantity.sum();
    var where =
        o.businessId.equals(businessId) &
        o.deletedAt.isNull() &
        i.deletedAt.isNull() &
        i.productId.isNotNull() &
        o.status.isNotInValues([OrderStatus.cancelled]) &
        o.deliveryDate.equalsValue(day);
    if (excludeOrderId != null) where &= o.id.equals(excludeOrderId).not();
    final rows =
        await (db.selectOnly(i)
              ..join([innerJoin(o, o.id.equalsExp(i.orderId))])
              ..addColumns([i.productId, sum])
              ..where(where)
              ..groupBy([i.productId]))
            .get();
    return {for (final r in rows) r.read(i.productId)!: r.read(sum) ?? 0};
  }

  Future<List<CapacityWarning>> check(
    DateTime? day,
    List<CapacityLine> lines, {
    String? excludeOrderId,
  }) async {
    if (day == null) return const [];
    final mine = <String, double>{};
    for (final l in lines) {
      if (l.productId != null) {
        mine[l.productId!] = (mine[l.productId!] ?? 0) + l.quantity;
      }
    }
    if (mine.isEmpty) return const [];
    final products =
        await (db.select(db.products)..where(
              (p) =>
                  p.id.isIn(mine.keys) &
                  p.businessId.equals(businessId) &
                  p.deletedAt.isNull() &
                  p.dailyCapacity.isNotNull(),
            ))
            .get();
    if (products.isEmpty) return const [];
    final booked = await bookedOn(day, excludeOrderId: excludeOrderId);
    return [
      for (final p in products)
        if ((booked[p.id] ?? 0) + mine[p.id]! > p.dailyCapacity!)
          (
            productId: p.id,
            name: p.name,
            total: (booked[p.id] ?? 0) + mine[p.id]!,
            capacity: p.dailyCapacity!,
          ),
    ];
  }
}

final capacityCheckerProvider = Provider<CapacityChecker>(
  (ref) => CapacityChecker(
    ref.watch(appDatabaseProvider),
    businessId: requireBusinessId(ref),
  ),
);
