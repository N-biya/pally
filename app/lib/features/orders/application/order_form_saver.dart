import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/utils/phone.dart';
import 'package:parchi/features/orders/application/order_form.dart';
import 'package:parchi/features/orders/data/order_service.dart';
import 'package:uuid/uuid.dart';

/// Saves an [OrderForm] in one transaction: a typed-in customer is created
/// (or matched by phone), a new delivery address is remembered on the
/// customer, then the order and its lines are written.
class OrderFormSaver {
  OrderFormSaver({
    required this.service,
    required this.customers,
    required this.addresses,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final OrderService service;
  final CustomerRepository customers;
  final CustomerAddressRepository addresses;
  final DateTime Function() _clock;

  /// [rawMessage] and [parseJobId] record where an AI-read order came
  /// from (the shared text/transcript and its capture draft).
  Future<Order> save(
    OrderForm form, {
    OrderSource source = OrderSource.manual,
    String? rawMessage,
    String? parseJobId,
  }) {
    assert(form.problems.isEmpty, 'validate before saving');
    return service.db.transaction(() async {
      final now = _clock().toUtc();
      final customer = form.customer ?? await _createCustomer(form, now);
      final delivery = form.deliveryType == DeliveryType.delivery;
      final address = form.address.trim();
      if (delivery && address.isNotEmpty) {
        await _rememberAddress(customer.id, address, now);
      }
      final base =
          form.existing ??
          Order(
            id: const Uuid().v7(),
            businessId: service.businessId,
            orderNumber: 0,
            source: source,
            createdAt: now,
            updatedAt: now,
          );
      final notes = form.notes.trim();
      return service.save(
        base.copyWith(
          customerId: customer.id,
          deliveryType: form.deliveryType,
          deliveryDate: form.date,
          windowStart: form.windowStart,
          windowEnd: form.windowEnd,
          addressText: delivery && address.isNotEmpty ? address : null,
          mapsUrl: delivery ? base.mapsUrl : null,
          deliveryChargePaisa: form.effectiveDeliveryChargePaisa,
          discountPaisa: form.discountPaisa,
          notes: notes.isEmpty ? null : notes,
          rawMessage: rawMessage ?? base.rawMessage,
          parseJobId: parseJobId ?? base.parseJobId,
        ),
        [for (final l in form.lines) l.toDraft()],
      );
    });
  }

  Future<Customer> _createCustomer(OrderForm form, DateTime now) async {
    final phone = Phone.normalize(form.newCustomerPhone);
    if (phone != null) {
      final existing = await customers.findByPhone(phone);
      if (existing != null) return existing;
    }
    return customers.upsert(
      Customer(
        id: const Uuid().v7(),
        businessId: service.businessId,
        name: form.newCustomerName,
        phone: phone,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<void> _rememberAddress(
    String customerId,
    String text,
    DateTime now,
  ) async {
    final saved = await addresses.forCustomer(customerId);
    final norm = text.toLowerCase();
    if (saved.any((a) => a.addressText.trim().toLowerCase() == norm)) return;
    await addresses.upsert(
      CustomerAddress(
        id: const Uuid().v7(),
        businessId: service.businessId,
        customerId: customerId,
        addressText: text,
        isDefault: saved.isEmpty,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }
}

final orderFormSaverProvider = Provider<OrderFormSaver>(
  (ref) => OrderFormSaver(
    service: ref.watch(orderServiceProvider),
    customers: ref.watch(customerRepositoryProvider),
    addresses: ref.watch(customerAddressRepositoryProvider),
  ),
);
