import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/mappers/wire_base.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/sync/wire.dart';

extension OrderRowMapper on OrderRow {
  Order toDomain() => Order(
    id: id,
    businessId: businessId,
    orderNumber: orderNumber,
    customerId: customerId,
    status: status,
    source: source,
    deliveryType: deliveryType,
    deliveryDate: deliveryDate,
    windowStart: windowStart,
    windowEnd: windowEnd,
    addressText: addressText,
    mapsUrl: mapsUrl,
    deliveryChargePaisa: deliveryCharge,
    discountPaisa: discount,
    subtotalPaisa: subtotal,
    totalPaisa: total,
    notes: notes,
    rawMessage: rawMessage,
    parseJobId: parseJobId,
    cancelledReason: cancelledReason,
    confirmedAt: confirmedAt,
    deliveredAt: deliveredAt,
    paymentStatus: paymentStatus,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );
}

extension OrderMapper on Order {
  OrderRow toRow() => OrderRow(
    id: id,
    businessId: businessId,
    orderNumber: orderNumber,
    customerId: customerId,
    status: status,
    source: source,
    deliveryType: deliveryType,
    deliveryDate: deliveryDate,
    windowStart: windowStart,
    windowEnd: windowEnd,
    addressText: addressText,
    mapsUrl: mapsUrl,
    deliveryCharge: deliveryChargePaisa,
    discount: discountPaisa,
    subtotal: subtotalPaisa,
    total: totalPaisa,
    notes: notes,
    rawMessage: rawMessage,
    parseJobId: parseJobId,
    cancelledReason: cancelledReason,
    confirmedAt: confirmedAt,
    deliveredAt: deliveredAt,
    paymentStatus: paymentStatus,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );

  /// `payment_status` is a local cache and is never sent.
  WireRow toWire() => {
    ...baseToWire(this),
    'order_number': orderNumber,
    'customer_id': customerId,
    'status': status.dbValue,
    'source': source.dbValue,
    'delivery_type': deliveryType.dbValue,
    'delivery_date': deliveryDate == null ? null : dateToWire(deliveryDate!),
    'window_start': windowStart == null ? null : timeToWire(windowStart!),
    'window_end': windowEnd == null ? null : timeToWire(windowEnd!),
    'address_text': addressText,
    'maps_url': mapsUrl,
    'delivery_charge': paisaToWire(deliveryChargePaisa),
    'discount': paisaToWire(discountPaisa),
    'subtotal': paisaToWire(subtotalPaisa),
    'total': paisaToWire(totalPaisa),
    'notes': notes,
    'raw_message': rawMessage,
    'parse_job_id': parseJobId,
    'cancelled_reason': cancelledReason,
    'confirmed_at': confirmedAt == null ? null : timestampToWire(confirmedAt!),
    'delivered_at': deliveredAt == null ? null : timestampToWire(deliveredAt!),
  };
}

/// [paymentStatus] is the locally cached value to keep (it isn't on the
/// wire); callers recompute it after the pull.
Order orderFromWire(
  WireRow j, {
  PaymentStatus paymentStatus = PaymentStatus.unpaid,
}) => Order(
  id: j.str('id'),
  businessId: j.str('business_id'),
  orderNumber: j.integer('order_number'),
  customerId: j.strOrNull('customer_id'),
  status: dbEnumFrom(OrderStatus.values, j.str('status')),
  source: dbEnumFrom(OrderSource.values, j.str('source')),
  deliveryType: dbEnumFrom(DeliveryType.values, j.str('delivery_type')),
  deliveryDate: j['delivery_date'] == null
      ? null
      : dateFromWire(j['delivery_date']),
  windowStart: j['window_start'] == null
      ? null
      : timeFromWire(j['window_start']),
  windowEnd: j['window_end'] == null ? null : timeFromWire(j['window_end']),
  addressText: j.strOrNull('address_text'),
  mapsUrl: j.strOrNull('maps_url'),
  deliveryChargePaisa: j.paisa('delivery_charge'),
  discountPaisa: j.paisa('discount'),
  subtotalPaisa: j.paisa('subtotal'),
  totalPaisa: j.paisa('total'),
  notes: j.strOrNull('notes'),
  rawMessage: j.strOrNull('raw_message'),
  parseJobId: j.strOrNull('parse_job_id'),
  cancelledReason: j.strOrNull('cancelled_reason'),
  confirmedAt: j.tsOrNull('confirmed_at'),
  deliveredAt: j.tsOrNull('delivered_at'),
  paymentStatus: paymentStatus,
  createdAt: j.ts('created_at'),
  updatedAt: j.ts('updated_at'),
  serverUpdatedAt: j.tsOrNull('server_updated_at'),
  deletedAt: j.tsOrNull('deleted_at'),
);

extension OrderItemRowMapper on OrderItemRow {
  OrderItem toDomain() => OrderItem(
    id: id,
    businessId: businessId,
    orderId: orderId,
    productId: productId,
    variantId: variantId,
    itemName: itemName,
    variantName: variantName,
    quantity: quantity,
    unitPricePaisa: unitPrice,
    lineTotalPaisa: lineTotal,
    customNote: customNote,
    sortOrder: sortOrder,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );
}

extension OrderItemMapper on OrderItem {
  OrderItemRow toRow() => OrderItemRow(
    id: id,
    businessId: businessId,
    orderId: orderId,
    productId: productId,
    variantId: variantId,
    itemName: itemName,
    variantName: variantName,
    quantity: quantity,
    unitPrice: unitPricePaisa,
    lineTotal: lineTotalPaisa,
    customNote: customNote,
    sortOrder: sortOrder,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );

  WireRow toWire() => {
    ...baseToWire(this),
    'order_id': orderId,
    'product_id': productId,
    'variant_id': variantId,
    'item_name': itemName,
    'variant_name': variantName,
    'quantity': quantityToWire(quantity),
    'unit_price': paisaToWire(unitPricePaisa),
    'line_total': paisaToWire(lineTotalPaisa),
    'custom_note': customNote,
    'sort_order': sortOrder,
  };
}

OrderItem orderItemFromWire(WireRow j) => OrderItem(
  id: j.str('id'),
  businessId: j.str('business_id'),
  orderId: j.str('order_id'),
  productId: j.strOrNull('product_id'),
  variantId: j.strOrNull('variant_id'),
  itemName: j.str('item_name'),
  variantName: j.strOrNull('variant_name'),
  quantity: quantityFromWire(j['quantity']),
  unitPricePaisa: j.paisa('unit_price'),
  lineTotalPaisa: j.paisa('line_total'),
  customNote: j.strOrNull('custom_note'),
  sortOrder: j.integer('sort_order'),
  createdAt: j.ts('created_at'),
  updatedAt: j.ts('updated_at'),
  serverUpdatedAt: j.tsOrNull('server_updated_at'),
  deletedAt: j.tsOrNull('deleted_at'),
);
