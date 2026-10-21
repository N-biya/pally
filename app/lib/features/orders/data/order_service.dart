import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/features/orders/domain/order_status_flow.dart';
import 'package:parchi/features/reminders/order_reminders.dart';
import 'package:uuid/uuid.dart';

/// One line being saved. Names are snapshots taken at order time, so later
/// catalog edits don't rewrite old orders.
typedef ItemDraft = ({
  String? id,
  String? productId,
  String? variantId,
  String itemName,
  String? variantName,
  double quantity,
  int unitPricePaisa,
  String? customNote,
});

/// Saving and changing orders (ORD-01). Everything for one save happens in
/// a single transaction: the order (with fresh totals), its lines, removed
/// lines, and the outbox entries.
class OrderService {
  OrderService({
    required this.db,
    required this.businessId,
    DateTime Function()? clock,
    Future<void> Function(Order order)? onOrderChanged,
  }) : _clock = clock ?? DateTime.now,
       orders = OrderRepository(
         db,
         businessId: businessId,
         clock: clock,
         onChanged: onOrderChanged,
       ),
       payments = PaymentRepository(db, businessId: businessId, clock: clock);

  final AppDatabase db;
  final String businessId;
  final DateTime Function() _clock;
  final OrderRepository orders;
  final PaymentRepository payments;
  late final OrderItemRepository items = OrderItemRepository(
    db,
    businessId: businessId,
    clock: _clock,
    orders: orders,
  );

  DateTime _now() => _clock().toUtc();

  /// Order number = highest local number + 1 (ARCH §4.5).
  Future<int> nextOrderNumber() async {
    final max = db.orders.orderNumber.max();
    final row =
        await (db.selectOnly(db.orders)
              ..addColumns([max])
              ..where(db.orders.businessId.equals(businessId)))
            .getSingle();
    return (row.read(max) ?? 1000) + 1;
  }

  /// Creates or updates [order] with exactly [lines]. New orders (no row
  /// yet) get the next number. Totals are always recomputed.
  Future<Order> save(Order order, List<ItemDraft> lines) =>
      db.transaction(() async {
        final existing = await orders.getById(order.id);
        final now = _now();
        final number = existing?.orderNumber ?? await nextOrderNumber();
        final lineTotals = [
          for (final l in lines)
            lineTotal(quantity: l.quantity, unitPricePaisa: l.unitPricePaisa),
        ];
        final sub = subtotal(lineTotals);
        final saved = await orders.upsert(
          order.copyWith(
            orderNumber: number,
            createdAt: existing?.createdAt ?? order.createdAt,
            subtotalPaisa: sub,
            totalPaisa: orderTotal(
              subtotalPaisa: sub,
              deliveryChargePaisa: order.deliveryChargePaisa,
              discountPaisa: order.discountPaisa,
            ),
          ),
        );

        final keep = <String>{};
        for (final (i, l) in lines.indexed) {
          final id = l.id ?? const Uuid().v7();
          keep.add(id);
          final previous = l.id == null ? null : await items.getById(id);
          await items.upsert(
            OrderItem(
              id: id,
              businessId: businessId,
              orderId: saved.id,
              productId: l.productId,
              variantId: l.variantId,
              itemName: l.itemName.trim(),
              variantName: l.variantName,
              quantity: l.quantity,
              unitPricePaisa: l.unitPricePaisa,
              lineTotalPaisa: lineTotals[i],
              customNote: l.customNote,
              sortOrder: i,
              createdAt: previous?.createdAt ?? now,
              updatedAt: now,
            ),
          );
        }
        for (final old in await items.forOrder(saved.id)) {
          if (!keep.contains(old.id)) await items.softDelete(old.id);
        }
        return (await orders.getById(saved.id))!;
      });

  /// Changes status per [OrderStatusFlow]; throws TransitionException.
  Future<Order> transition(String orderId, OrderStatus to, {String? reason}) =>
      db.transaction(() async {
        final o = await orders.getById(orderId);
        if (o == null) throw StateError('Order not found');
        return orders.upsert(
          OrderStatusFlow.apply(o, to, now: _now(), reason: reason),
        );
      });

  /// Delivered from the delivery list (DLV-02): the order becomes
  /// Delivered and, if [cashPaisa] > 0, a cash payment (final) is recorded,
  /// both in one transaction.
  Future<Order> deliver(String orderId, {int cashPaisa = 0}) =>
      db.transaction(() async {
        final delivered = await transition(orderId, OrderStatus.delivered);
        if (cashPaisa > 0) {
          final now = _now();
          await payments.upsert(
            Payment(
              id: const Uuid().v7(),
              businessId: businessId,
              orderId: orderId,
              customerId: delivered.customerId,
              amountPaisa: cashPaisa,
              method: PaymentMethod.cash,
              kind: PaymentKind.finalPayment,
              paidAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          );
        }
        return delivered;
      });

  /// Undo for a [transition]: puts back the status and its timestamps from
  /// [before], keeping any other edits made since.
  Future<Order> undoTransition(Order before) => db.transaction(() async {
    final o = await orders.getById(before.id);
    if (o == null) throw StateError('Order not found');
    return orders.upsert(
      o.copyWith(
        status: before.status,
        confirmedAt: before.confirmedAt,
        deliveredAt: before.deliveredAt,
        cancelledReason: before.cancelledReason,
      ),
    );
  });

  /// Repeat order (ORD-07): same customer, lines, delivery type, address
  /// and window, on [date]; status New, a new number, no payments, notes
  /// or original message.
  Future<Order> duplicate(String orderId, DateTime date) =>
      db.transaction(() async {
        final o = await orders.getById(orderId);
        if (o == null) throw StateError('Order not found');
        final now = _now();
        return save(
          Order(
            id: const Uuid().v7(),
            businessId: businessId,
            orderNumber: 0,
            source: OrderSource.manual,
            createdAt: now,
            updatedAt: now,
            customerId: o.customerId,
            deliveryType: o.deliveryType,
            deliveryDate: date,
            windowStart: o.windowStart,
            windowEnd: o.windowEnd,
            addressText: o.addressText,
            mapsUrl: o.mapsUrl,
            deliveryChargePaisa: o.deliveryChargePaisa,
            discountPaisa: o.discountPaisa,
          ),
          [
            for (final i in await items.forOrder(orderId))
              (
                id: null,
                productId: i.productId,
                variantId: i.variantId,
                itemName: i.itemName,
                variantName: i.variantName,
                quantity: i.quantity,
                unitPricePaisa: i.unitPricePaisa,
                customNote: i.customNote,
              ),
          ],
        );
      });

  /// Soft-deletes the order with its lines and payments.
  Future<void> delete(String orderId) => db.transaction(() async {
    for (final i in await items.forOrder(orderId)) {
      await items.softDelete(i.id);
    }
    final pays =
        await (payments.live()..where((p) => p.orderId.equals(orderId))).get();
    for (final p in pays) {
      await payments.softDelete(p.id);
    }
    await orders.softDelete(orderId);
  });
}

final orderServiceProvider = Provider<OrderService>(
  (ref) => OrderService(
    db: ref.watch(appDatabaseProvider),
    businessId: requireBusinessId(ref),
    onOrderChanged: ref.watch(orderRemindersProvider).sync,
  ),
);
