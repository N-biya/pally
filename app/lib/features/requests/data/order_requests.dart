import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/sync/wire.dart';
import 'package:parchi/features/orders/data/order_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// A line the server priced (WEB-04); prices are paisa.
typedef RequestLine = ({
  String productId,
  String? variantId,
  String name,
  String? variantName,
  int qty,
  int unitPaisa,
  String? note,
});

/// An order request from the order page (WEB-06). Untrusted customer
/// input: shown as plain text and only becomes an order when accepted.
typedef OrderRequest = ({
  String id,
  int number,
  String customerName,
  String customerPhone,
  DeliveryType deliveryType,
  DateTime deliveryDate,
  int? windowStart,
  int? windowEnd,
  String? address,
  String? note,
  List<RequestLine> lines,
  int deliveryPaisa,
  int totalPaisa,
  int? claimedPaisa,
  String? proofPath,
});

OrderRequest requestFromWire(Map<String, dynamic> j) {
  final priced = j['priced'] as Map<String, dynamic>;
  return (
    id: j['id'] as String,
    number: j['request_number'] as int,
    customerName: j['customer_name'] as String,
    customerPhone: j['customer_phone'] as String,
    deliveryType: dbEnumFrom(DeliveryType.values, j['delivery_type'] as String),
    deliveryDate: dateFromWire(j['delivery_date']),
    windowStart: j['window_start'] == null
        ? null
        : timeFromWire(j['window_start']),
    windowEnd: j['window_end'] == null ? null : timeFromWire(j['window_end']),
    address: j['address_text'] as String?,
    note: j['customer_note'] as String?,
    lines: [
      for (final l in (priced['lines'] as List).cast<Map<String, dynamic>>())
        (
          productId: l['productId'] as String,
          variantId: l['variantId'] as String?,
          name: l['name'] as String,
          variantName: l['variantName'] as String?,
          qty: (l['qty'] as num).toInt(),
          unitPaisa: (l['unitPaisa'] as num).toInt(),
          note: l['note'] as String?,
        ),
    ],
    deliveryPaisa: (priced['deliveryPaisa'] as num).toInt(),
    totalPaisa: (priced['totalPaisa'] as num).toInt(),
    claimedPaisa: j['claimed_amount'] == null
        ? null
        : paisaFromWire(j['claimed_amount']),
    proofPath: j['proof_path'] as String?,
  );
}

/// Server access for requests (online only: they arrive online anyway).
class OrderRequestsApi {
  OrderRequestsApi(this._client);

  final SupabaseClient _client;

  Future<List<OrderRequest>> pending() async {
    final rows = await _client
        .from('order_requests')
        .select()
        .eq('status', 'new')
        .order('created_at');
    return [for (final r in rows) requestFromWire(r)];
  }

  /// False when another phone already resolved it differently.
  Future<bool> resolve(
    String id,
    String status, {
    String? orderId,
    String? reason,
  }) async => await _client.rpc<bool>(
    'resolve_order_request',
    params: {
      'rid': id,
      'new_status': status,
      'order_id': orderId,
      'reason': reason,
    },
  );

  /// Deletes a customer's requests and their screenshots (WEB-08).
  Future<void> deleteForPhone(String phone) async {
    final paths = await _client.rpc<List<dynamic>>(
      'delete_customer_requests',
      params: {'phone': phone},
    );
    final files = paths.whereType<String>().toList();
    if (files.isNotEmpty) {
      await _client.storage.from('request-proofs').remove(files);
    }
  }

  /// 60-second link to the customer's screenshot.
  Future<String> proofUrl(String path) =>
      _client.storage.from('request-proofs').createSignedUrl(path, 60);
}

final orderRequestsApiProvider = Provider<OrderRequestsApi>(
  (ref) => OrderRequestsApi(Supabase.instance.client),
);

final FutureProvider<List<OrderRequest>> pendingRequestsProvider =
    FutureProvider.autoDispose<List<OrderRequest>>(
      (ref) => ref.watch(orderRequestsApiProvider).pending(),
    );

/// Accept (WEB-06). The request is claimed on the server first, with the
/// request's id as the order id, so tapping twice (or two phones) can never
/// make two orders; then the customer is matched or created by phone and a
/// normal order (source web) is saved through [OrderService]. Returns null
/// when the request was already handled differently.
class RequestAcceptor {
  RequestAcceptor(this.ref);

  final Ref ref;

  Future<Order?> accept(OrderRequest r) async {
    final claimed = await ref
        .read(orderRequestsApiProvider)
        .resolve(r.id, 'accepted', orderId: r.id);
    if (!claimed) return null;
    final existing = await ref.read(orderRepositoryProvider).getById(r.id);
    if (existing != null) return existing;
    final customers = ref.read(customerRepositoryProvider);
    final now = DateTime.now().toUtc();
    final customer =
        await customers.findByPhone(r.customerPhone) ??
        await customers.upsert(
          Customer(
            id: const Uuid().v7(),
            businessId: requireBusinessId(ref),
            name: r.customerName,
            phone: r.customerPhone,
            createdAt: now,
            updatedAt: now,
          ),
        );
    final order = await ref.read(orderServiceProvider).save(
      Order(
        id: r.id,
        businessId: requireBusinessId(ref),
        orderNumber: 0,
        source: OrderSource.web,
        createdAt: now,
        updatedAt: now,
        customerId: customer.id,
        deliveryType: r.deliveryType,
        deliveryDate: r.deliveryDate,
        windowStart: r.windowStart,
        windowEnd: r.windowEnd,
        addressText: r.address,
        deliveryChargePaisa: r.deliveryPaisa,
        notes: r.note,
      ),
      [
        for (final l in r.lines)
          (
            id: null,
            productId: l.productId,
            variantId: l.variantId,
            itemName: l.name,
            variantName: l.variantName,
            quantity: l.qty.toDouble(),
            unitPricePaisa: l.unitPaisa,
            customNote: l.note,
          ),
      ],
    );
    return order;
  }
}

final requestAcceptorProvider = Provider<RequestAcceptor>(RequestAcceptor.new);
