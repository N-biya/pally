import 'package:flutter/foundation.dart';
import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/features/orders/data/order_service.dart';

/// One editable line of the form.
@immutable
class OrderLine {
  const OrderLine({
    required this.name,
    required this.quantity,
    required this.unitPricePaisa,
    this.id,
    this.productId,
    this.variantId,
    this.variantName,
    this.note,
    this.step = 1,
  });

  factory OrderLine.fromItem(OrderItem i) => OrderLine(
    id: i.id,
    productId: i.productId,
    variantId: i.variantId,
    name: i.itemName,
    variantName: i.variantName,
    quantity: i.quantity,
    unitPricePaisa: i.unitPricePaisa,
    note: i.customNote,
    step: i.quantity % 1 == 0 ? 1 : 0.5,
  );

  final String? id;
  final String? productId;
  final String? variantId;
  final String name;
  final String? variantName;
  final double quantity;
  final int unitPricePaisa;
  final String? note;

  /// Stepper increment: 0.5 for weighed products (kg, lb), else 1.
  final double step;

  bool get isCustom => productId == null;
  int get totalPaisa =>
      lineTotal(quantity: quantity, unitPricePaisa: unitPricePaisa);

  OrderLine withQuantity(double q) => OrderLine(
    id: id,
    productId: productId,
    variantId: variantId,
    name: name,
    variantName: variantName,
    quantity: q,
    unitPricePaisa: unitPricePaisa,
    note: note,
    step: step,
  );

  OrderLine withoutId() => OrderLine(
    productId: productId,
    variantId: variantId,
    name: name,
    variantName: variantName,
    quantity: quantity,
    unitPricePaisa: unitPricePaisa,
    note: note,
    step: step,
  );

  ItemDraft toDraft() => (
    id: id,
    productId: productId,
    variantId: variantId,
    itemName: name,
    variantName: variantName,
    quantity: quantity,
    unitPricePaisa: unitPricePaisa,
    customNote: (note?.trim().isEmpty ?? true) ? null : note!.trim(),
  );
}

/// What's missing before the order can be saved.
enum OrderFormProblem { customer, items, date, money }

/// The manual order form's state (ORD-02), also used for editing. Plain
/// `ChangeNotifier` so the screen can rebuild sections independently.
class OrderForm extends ChangeNotifier {
  OrderForm({
    this.existing,
    List<OrderItem> items = const [],
    Customer? customer,
    int defaultDeliveryChargePaisa = 0,
    DateTime? defaultDate,
  }) : _customer = customer,
       lines = [for (final i in items) OrderLine.fromItem(i)],
       deliveryType = existing?.deliveryType ?? DeliveryType.delivery,
       date = existing?.deliveryDate ?? defaultDate,
       windowStart = existing?.windowStart,
       windowEnd = existing?.windowEnd,
       address = existing?.addressText ?? '',
       deliveryChargePaisa =
           existing?.deliveryChargePaisa ?? defaultDeliveryChargePaisa,
       discountPaisa = existing?.discountPaisa ?? 0,
       notes = existing?.notes ?? '';

  final Order? existing;
  bool get isEdit => existing != null;

  Customer? _customer;
  Customer? get customer => _customer;

  /// A customer typed in rather than picked; created on save.
  String newCustomerName = '';
  String newCustomerPhone = '';

  final List<OrderLine> lines;
  DeliveryType deliveryType;

  /// Karachi calendar day as a UTC midnight.
  DateTime? date;
  int? windowStart;
  int? windowEnd;
  String address;
  int deliveryChargePaisa;
  int discountPaisa;
  String notes;

  /// A money field holds text that isn't an amount.
  bool chargeInvalid = false;
  bool discountInvalid = false;

  bool get hasCustomer =>
      _customer != null || newCustomerName.trim().isNotEmpty;

  int get subtotalPaisa => subtotal(lines.map((l) => l.totalPaisa));
  int get effectiveDeliveryChargePaisa =>
      deliveryType == DeliveryType.pickup ? 0 : deliveryChargePaisa;
  int get totalPaisa => orderTotal(
    subtotalPaisa: subtotalPaisa,
    deliveryChargePaisa: effectiveDeliveryChargePaisa,
    discountPaisa: discountPaisa,
  );

  Set<OrderFormProblem> get problems => {
    if (!hasCustomer) OrderFormProblem.customer,
    if (lines.isEmpty) OrderFormProblem.items,
    if (date == null) OrderFormProblem.date,
    if ((chargeInvalid && deliveryType == DeliveryType.delivery) ||
        discountInvalid)
      OrderFormProblem.money,
  };

  void pickCustomer(Customer? c) {
    _customer = c;
    if (c != null) {
      newCustomerName = '';
      newCustomerPhone = '';
    }
    notifyListeners();
  }

  void addLine(OrderLine l) {
    lines.add(l);
    notifyListeners();
  }

  void replaceLine(int i, OrderLine l) {
    lines[i] = l;
    notifyListeners();
  }

  void removeLine(int i) {
    lines.removeAt(i);
    notifyListeners();
  }

  void setQuantity(int i, double q) => replaceLine(i, lines[i].withQuantity(q));

  void setDeliveryType(DeliveryType t) {
    deliveryType = t;
    notifyListeners();
  }

  void setDate(DateTime d) {
    date = d;
    notifyListeners();
  }

  void setWindow(int? start, int? end) {
    windowStart = start;
    windowEnd = end;
    notifyListeners();
  }

  /// "Same as last time" (V2-G-01): the lines, delivery type, window,
  /// address and charge of [last]; the date stays as it is. Lines are new
  /// (no ids) so saving never touches the old order.
  void repeat(Order last, List<OrderItem> items) {
    lines
      ..clear()
      ..addAll([
        for (final i in items) OrderLine.fromItem(i).withoutId(),
      ]);
    deliveryType = last.deliveryType;
    windowStart = last.windowStart;
    windowEnd = last.windowEnd;
    address = last.addressText ?? '';
    deliveryChargePaisa = last.deliveryChargePaisa;
    chargeInvalid = false;
    notifyListeners();
  }

  /// For text fields: store without rebuilding the field itself, but let
  /// totals refresh.
  void touch() => notifyListeners();
}
