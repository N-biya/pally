import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/synced_model.dart';

part 'order.freezed.dart';

@freezed
abstract class Order with _$Order implements SyncedModel {
  const factory Order({
    required String id,
    required String businessId,
    required int orderNumber,
    required OrderSource source,
    required DateTime createdAt,
    required DateTime updatedAt,
    String? customerId,
    @Default(OrderStatus.newOrder) OrderStatus status,
    @Default(DeliveryType.delivery) DeliveryType deliveryType,

    /// Karachi calendar day as a UTC midnight.
    DateTime? deliveryDate,

    /// Minutes since midnight.
    int? windowStart,
    int? windowEnd,
    String? addressText,
    String? mapsUrl,
    @Default(0) int deliveryChargePaisa,
    @Default(0) int discountPaisa,
    @Default(0) int subtotalPaisa,
    @Default(0) int totalPaisa,
    String? notes,
    String? rawMessage,
    String? parseJobId,
    String? cancelledReason,
    DateTime? confirmedAt,
    DateTime? deliveredAt,

    /// Local-only cache; never sent to the server.
    @Default(PaymentStatus.unpaid) PaymentStatus paymentStatus,
    DateTime? serverUpdatedAt,
    DateTime? deletedAt,
  }) = _Order;
}

@freezed
abstract class OrderItem with _$OrderItem implements SyncedModel {
  const factory OrderItem({
    required String id,
    required String businessId,
    required String orderId,
    required String itemName,
    required double quantity,
    required int unitPricePaisa,
    required int lineTotalPaisa,
    required DateTime createdAt,
    required DateTime updatedAt,
    String? productId,
    String? variantId,
    String? variantName,
    String? customNote,
    @Default(0) int sortOrder,
    DateTime? serverUpdatedAt,
    DateTime? deletedAt,
  }) = _OrderItem;
}
