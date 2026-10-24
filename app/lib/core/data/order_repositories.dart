import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/data/synced_repository.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/db/mappers/order_mappers.dart';
import 'package:parchi/core/db/mappers/payment_messaging_mappers.dart';
import 'package:parchi/core/db/tables/synced_tables.dart';
import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/core/models/transaction_ref.dart';

/// Recomputes the local-only `orders.payment_status` cache (DB-04). Writes
/// only that column: no `updated_at` change and no outbox entry, since it
/// never syncs. Call after pulls too (SYNC tickets).
class PaymentStatusUpdater {
  PaymentStatusUpdater(this.db);

  final AppDatabase db;

  Future<void> recompute(String orderId) async {
    final order = await (db.select(
      db.orders,
    )..where((o) => o.id.equals(orderId))).getSingleOrNull();
    if (order == null) return;
    final payments = await (db.select(
      db.payments,
    )..where((p) => p.orderId.equals(orderId) & p.deletedAt.isNull())).get();
    final status = paymentStatus(
      totalPaisa: order.total,
      paidPaisa: paidAmount(payments.map((p) => p.toDomain())),
    );
    if (status == order.paymentStatus) return;
    await (db.update(db.orders)..where((o) => o.id.equals(orderId))).write(
      OrdersCompanion(paymentStatus: Value(status)),
    );
  }
}

/// Orders (DB-03 base). ORD-01 adds numbering and queries.
class OrderRepository extends SyncedRepository<Orders, OrderRow, Order> {
  OrderRepository(
    super.db, {
    required super.businessId,
    super.clock,
    this.onChanged,
  });

  /// Called after every write, e.g. to book or drop the order's reminder
  /// (REM-03). Deleted orders arrive with `deletedAt` set.
  final Future<void> Function(Order order)? onChanged;

  late final _status = PaymentStatusUpdater(db);

  @override
  $OrdersTable get table => db.orders;
  @override
  OrderRow toRow(Order model) => model.toRow();
  @override
  Order toDomain(OrderRow row) => row.toDomain();
  @override
  Map<String, Object?> toWire(Order model) => model.toWire();
  @override
  Order stamp(
    Order model, {
    required DateTime updatedAt,
    DateTime? deletedAt,
  }) => model.copyWith(updatedAt: updatedAt, deletedAt: deletedAt);

  /// Totals or status changed: payment status may have too.
  @override
  Future<void> afterWrite(Order model) async {
    await _status.recompute(model.id);
    await onChanged?.call(model);
  }

  /// A customer's live orders, newest first (CUS-04 history).
  Stream<List<Order>> watchForCustomer(String customerId) =>
      (live()
            ..where((o) => o.customerId.equals(customerId))
            ..orderBy([(o) => OrderingTerm.desc(o.createdAt)]))
          .watch()
          .map((rows) => rows.map(toDomain).toList());
}

/// Order lines. Any change recomputes the order's subtotal/total
/// (ARCH §4.4), which in turn refreshes its payment status.
class OrderItemRepository
    extends SyncedRepository<OrderItems, OrderItemRow, OrderItem> {
  OrderItemRepository(
    super.db, {
    required super.businessId,
    super.clock,
    OrderRepository? orders,
  }) : _orders =
           orders ?? OrderRepository(db, businessId: businessId, clock: clock);

  final OrderRepository _orders;

  @override
  $OrderItemsTable get table => db.orderItems;
  @override
  OrderItemRow toRow(OrderItem model) => model.toRow();
  @override
  OrderItem toDomain(OrderItemRow row) => row.toDomain();
  @override
  Map<String, Object?> toWire(OrderItem model) => model.toWire();
  @override
  OrderItem stamp(
    OrderItem model, {
    required DateTime updatedAt,
    DateTime? deletedAt,
  }) => model.copyWith(updatedAt: updatedAt, deletedAt: deletedAt);

  Future<List<OrderItem>> forOrder(String orderId) async =>
      (await (live()
                ..where((i) => i.orderId.equals(orderId))
                ..orderBy([(i) => OrderingTerm.asc(i.sortOrder)]))
              .get())
          .map(toDomain)
          .toList();

  @override
  Future<void> afterWrite(OrderItem model) async {
    final order = await _orders.getById(model.orderId);
    if (order == null) return;
    final sub = subtotal(
      (await forOrder(order.id)).map((i) => i.lineTotalPaisa),
    );
    final total = orderTotal(
      subtotalPaisa: sub,
      deliveryChargePaisa: order.deliveryChargePaisa,
      discountPaisa: order.discountPaisa,
    );
    if (sub == order.subtotalPaisa && total == order.totalPaisa) return;
    await _orders.upsert(order.copyWith(subtotalPaisa: sub, totalPaisa: total));
  }
}

/// Payments (DB-03 base). PAY tickets add proof/OCR flows.
class PaymentRepository
    extends SyncedRepository<Payments, PaymentRow, Payment> {
  PaymentRepository(super.db, {required super.businessId, super.clock});

  late final _status = PaymentStatusUpdater(db);

  @override
  $PaymentsTable get table => db.payments;
  @override
  PaymentRow toRow(Payment model) => model.toRow();
  @override
  Payment toDomain(PaymentRow row) => row.toDomain();
  @override
  Map<String, Object?> toWire(Payment model) => model.toWire();
  @override
  Payment stamp(
    Payment model, {
    required DateTime updatedAt,
    DateTime? deletedAt,
  }) => model.copyWith(updatedAt: updatedAt, deletedAt: deletedAt);

  @override
  Future<void> afterWrite(Payment model) => _status.recompute(model.orderId);

  /// Saves [model]; if it moved to another order, that order's payment
  /// status is recomputed too.
  @override
  Future<Payment> upsert(Payment model) => db.transaction(() async {
    // PSEC-01: a transaction ID is used once per business, whatever the UI
    // does; the server enforces the same with a unique index.
    if (model.deletedAt == null && model.transactionRef != null) {
      final dup = await findByTransactionRef(
        model.transactionRef!,
        excludeId: model.id,
      );
      if (dup != null) throw DuplicateTransactionRefException(dup.id);
    }
    final before = await getById(model.id);
    final saved = await super.upsert(model);
    if (before != null && before.orderId != saved.orderId) {
      await _status.recompute(before.orderId);
    }
    return saved;
  });

  /// One order's live payments, oldest first (PAY-4).
  Stream<List<Payment>> watchForOrder(String orderId) =>
      (live()
            ..where((p) => p.orderId.equals(orderId))
            ..orderBy([(p) => OrderingTerm.asc(p.paidAt)]))
          .watch()
          .map((rows) => [for (final r in rows) r.toDomain()]);

  /// A customer's live payments, newest first (khata, PAY-4).
  Stream<List<Payment>> watchForCustomer(String customerId) =>
      (live()
            ..where((p) => p.customerId.equals(customerId))
            ..orderBy([(p) => OrderingTerm.desc(p.paidAt)]))
          .watch()
          .map((rows) => [for (final r in rows) r.toDomain()]);

  /// Another live payment with the same transaction ID (PAY-7), compared
  /// with [normalizeTransactionRef]; null if none or [ref] is blank.
  Future<Payment?> findByTransactionRef(String ref, {String? excludeId}) async {
    final key = normalizeTransactionRef(ref);
    if (key == null) return null;
    final q = live()
      ..where((p) => p.transactionRefNorm.equals(key))
      ..limit(1);
    if (excludeId != null) q.where((p) => p.id.equals(excludeId).not());
    return (await q.getSingleOrNull())?.toDomain();
  }
}

final orderRepositoryProvider = Provider<OrderRepository>(
  (ref) => OrderRepository(
    ref.watch(appDatabaseProvider),
    businessId: requireBusinessId(ref),
  ),
);

final orderItemRepositoryProvider = Provider<OrderItemRepository>(
  (ref) => OrderItemRepository(
    ref.watch(appDatabaseProvider),
    businessId: requireBusinessId(ref),
    orders: ref.watch(orderRepositoryProvider),
  ),
);

final paymentRepositoryProvider = Provider<PaymentRepository>(
  (ref) => PaymentRepository(
    ref.watch(appDatabaseProvider),
    businessId: requireBusinessId(ref),
  ),
);
