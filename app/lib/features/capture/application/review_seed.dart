import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show FutureProviderFamily, StreamProviderFamily;
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/models/business.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/utils/phone.dart';
import 'package:parchi/core/widgets/ai_field.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/domain/preprocess.dart';
import 'package:parchi/features/catalog/application/catalog_list.dart';
import 'package:parchi/features/catalog/data/product_repository.dart';
import 'package:parchi/features/orders/application/order_form.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';

/// An AI item that didn't match the catalog: the seller picks a product
/// or keeps it as a custom item (FE §5.8).
typedef UnmatchedItem = ({
  String rawText,
  String name,
  double quantity,
  String? note,
});

/// Everything the review screen highlights beyond the form's values.
class ReviewHints {
  const ReviewHints({
    required this.customer,
    required this.type,
    required this.date,
    required this.time,
    required this.address,
    required this.lines,
    required this.unmatched,
    required this.suggestions,
    required this.missing,
    required this.isOrder,
    this.advanceMentioned = false,
    this.advanceMethod,
    this.transcript,
  });

  final AiConfidence customer;
  final AiConfidence type;
  final AiConfidence date;
  final AiConfidence time;
  final AiConfidence address;

  /// Per matched line, in form order: confidence and the customer's words.
  final List<({AiConfidence confidence, String source})> lines;
  final List<UnmatchedItem> unmatched;

  /// Up to 3 fuzzy name matches when the phone didn't identify anyone.
  final List<Customer> suggestions;

  /// Server `missingFields` plus what's still empty (e.g. `delivery.windowStart`).
  final List<String> missing;
  final bool isOrder;
  final bool advanceMentioned;
  final String? advanceMethod;
  final String? transcript;
}

typedef ReviewSeed = ({OrderForm form, ReviewHints hints});

AiConfidence _conf(Object? v, {bool present = true}) {
  if (!present) return AiConfidence.missing;
  return switch (v) {
    'high' => AiConfidence.high,
    'medium' => AiConfidence.medium,
    _ => AiConfidence.low,
  };
}

int? _minutes(Object? hhmm) => hhmm is String ? parseHhMm(hhmm) : null;

/// Builds the review form from a parse result (ARCH §6.6): restore phone
/// tokens, match the customer (phone exact, else top-3 fuzzy suggestions
/// — the seller must pick or create), price lines from the catalog, and
/// apply the default delivery charge.
Future<ReviewSeed> seedFromResult({
  required Map<String, Object?> result,
  required String rawText,
  required List<CatalogEntry> catalog,
  required CustomerRepository customers,
  Business? business,
}) async {
  final phones = preprocess(rawText).phones;
  final customerJson = result['customer'] is Map
      ? (result['customer']! as Map).cast<String, Object?>()
      : const <String, Object?>{};
  final token = customerJson['phoneToken'];
  final restoredPhone = token is String ? phones[token] : null;
  final name =
      (customerJson['name'] as String?) ?? preprocess(rawText).nameHint;

  final matched = restoredPhone == null
      ? null
      : await customers.findByPhone(restoredPhone);
  final suggestions = matched != null || name == null
      ? const <Customer>[]
      : (await customers.search(name)).take(3).toList();

  final d = result['delivery'] is Map
      ? (result['delivery']! as Map).cast<String, Object?>()
      : const <String, Object?>{};
  final dConf = d['confidence'] is Map
      ? (d['confidence']! as Map).cast<String, Object?>()
      : const <String, Object?>{};
  final type = d['type'] == 'pickup'
      ? DeliveryType.pickup
      : DeliveryType.delivery;
  final date = d['date'] is String
      ? DateTime.tryParse('${d['date']}T00:00:00Z')
      : null;
  final start = _minutes(d['windowStart']);
  final end = _minutes(d['windowEnd']);
  final address = d['addressText'] is String
      ? restorePhones(d['addressText']! as String, phones)
      : null;

  final byProduct = {for (final e in catalog) e.product.id: e};
  final lines = <OrderLine>[];
  final lineHints = <({AiConfidence confidence, String source})>[];
  final unmatched = <UnmatchedItem>[];
  for (final raw in (result['items'] as List?) ?? const []) {
    if (raw is! Map) continue;
    final i = raw.cast<String, Object?>();
    final qty = (i['quantity'] as num?)?.toDouble() ?? 1;
    final note = i['customNote'] is String
        ? restorePhones(i['customNote']! as String, phones)
        : null;
    final entry = byProduct[i['productId']];
    if (entry == null) {
      unmatched.add((
        rawText: (i['rawText'] as String?) ?? '',
        name: (i['name'] as String?) ?? (i['rawText'] as String?) ?? '',
        quantity: qty,
        note: note,
      ));
      continue;
    }
    final variant = entry.variants
        .where((v) => v.id == i['variantId'])
        .firstOrNull;
    final weighed =
        entry.product.unit == ProductUnit.kg ||
        entry.product.unit == ProductUnit.lb;
    lines.add(
      OrderLine(
        productId: entry.product.id,
        variantId: variant?.id,
        name: entry.product.name,
        variantName: variant?.name,
        quantity: qty,
        unitPricePaisa: variant?.pricePaisa ?? entry.product.basePricePaisa,
        note: note,
        step: weighed ? 0.5 : 1,
      ),
    );
    // A product with variants but none chosen needs a look.
    final c = _conf(i['confidence']);
    lineHints.add((
      confidence:
          entry.variants.isNotEmpty && variant == null && c == AiConfidence.high
          ? AiConfidence.medium
          : c,
      source: (i['rawText'] as String?) ?? '',
    ));
  }

  final form =
      OrderForm(
          customer: matched,
          defaultDeliveryChargePaisa: business?.defaultDeliveryChargePaisa ?? 0,
        )
        ..deliveryType = type
        ..date = date
        ..windowStart = start
        ..windowEnd = start == null ? null : end
        ..address = address ?? ''
        ..notes = (result['notes'] as String?) ?? '';
  form.lines.addAll(lines);
  if (matched == null && name != null) {
    form
      ..newCustomerName = name
      ..newCustomerPhone = restoredPhone == null
          ? ''
          : (Phone.normalize(restoredPhone) == null
                ? restoredPhone
                : Phone.localDigits(Phone.normalize(restoredPhone)!));
  }

  final missing = <String>{
    for (final m in (result['missingFields'] as List?) ?? const [])
      if (m is String) m,
    if (date == null) 'delivery.date',
    if (start == null) 'delivery.windowStart',
    if (type == DeliveryType.delivery && (address ?? '').isEmpty)
      'delivery.addressText',
  }.toList();

  final payment = result['payment'] is Map
      ? (result['payment']! as Map).cast<String, Object?>()
      : const <String, Object?>{};

  return (
    form: form,
    hints: ReviewHints(
      isOrder: result['isOrder'] == true,
      customer: matched != null
          ? AiConfidence.high
          : _conf(customerJson['confidence'], present: name != null),
      type: d['type'] == 'unknown'
          ? AiConfidence.missing
          : _conf(dConf['type']),
      date: _conf(dConf['date'], present: date != null),
      time: _conf(dConf['time'], present: start != null),
      address: type == DeliveryType.pickup
          ? AiConfidence.high
          : _conf(dConf['address'], present: (address ?? '').isNotEmpty),
      lines: lineHints,
      unmatched: unmatched,
      suggestions: suggestions,
      missing: missing,
      advanceMentioned: payment['advanceMentioned'] == true,
      advanceMethod: payment['method'] as String?,
      transcript: result['transcript'] as String?,
    ),
  );
}

/// The review seed for a ready draft; null while it isn't ready. Reads
/// the draft once: the form owns its state afterwards (re-reading a draft
/// invalidates this provider).
final FutureProviderFamily<ReviewSeed?, String> reviewSeedProvider =
    FutureProvider.autoDispose.family<ReviewSeed?, String>((ref, id) async {
      final draft = await ref.watch(captureDraftRepositoryProvider).get(id);
      final json = draft?.parseResultJson;
      if (draft == null || json == null) return null;
      final result = jsonDecode(json);
      if (result is! Map) return null;
      final products = ref.watch(productRepositoryProvider);
      final catalog = catalogEntries(
        await products.watchCatalog().first,
        await products.watchAllVariants().first,
      );
      return seedFromResult(
        result: result.cast<String, Object?>(),
        rawText: draft.body ?? '',
        catalog: [
          for (final e in catalog)
            if (e.product.isActive) e,
        ],
        customers: ref.watch(customerRepositoryProvider),
        business: await ref.watch(currentBusinessProvider.future),
      );
    });

/// The draft, live (status changes drive the review screen's state).
final StreamProviderFamily<CaptureDraftRow?, String> captureDraftProvider =
    StreamProvider.autoDispose.family<CaptureDraftRow?, String>(
      (ref, id) => ref.watch(captureDraftRepositoryProvider).watch(id),
    );

/// A saved order's voice note, if its draft's local copy still exists
/// (usually not: it's deleted on save, SEC §9).
final FutureProviderFamily<String?, String> draftAudioPathProvider =
    FutureProvider.autoDispose.family<String?, String>((ref, draftId) async {
      final path =
          (await ref.watch(captureDraftRepositoryProvider).get(draftId))
              ?.audioPath;
      return path != null && File(path).existsSync() ? path : null;
    });
