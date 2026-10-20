import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/features/payments/domain/ocr/payment_ocr.dart';
import 'package:uuid/uuid.dart';

/// The record-payment form (PAY-02, FE §5.11). Amount is integer paisa.
class PaymentForm extends ChangeNotifier {
  PaymentForm({
    required this.order,
    required this.paidPaisa,
    Payment? existing,
    DateTime? now,
  }) : id = existing?.id ?? const Uuid().v7(),
       isEdit = existing != null,
       _createdAt = existing?.createdAt,
       amountPaisa = existing?.amountPaisa ?? 0,
       method = existing?.method ?? PaymentMethod.cash,
       kind =
           existing?.kind ??
           (paidPaisa > 0 ? PaymentKind.partial : PaymentKind.advance),
       paidAt = existing?.paidAt ?? (now ?? DateTime.now()).toUtc(),
       transactionRef = existing?.transactionRef ?? '',
       note = existing?.note ?? '',
       proofPath = existing?.proofPath,
       ocrText = existing?.ocrText;

  final Order order;

  /// Paid so far on the order (excluding this payment when editing it).
  final int paidPaisa;
  final String id;
  final bool isEdit;
  final DateTime? _createdAt;

  int amountPaisa;
  PaymentMethod method;
  PaymentKind kind;
  DateTime paidAt;
  String transactionRef;
  String note;

  /// Screenshot (PAY-04): local path until synced, then the storage key.
  String? proofPath;
  String? ocrText;

  /// What the screenshot said (PAY-04), for the "Detected" line and the
  /// fields' AI highlights; null without a read screenshot.
  PaymentOcr? detected;

  /// Set once a save was attempted, so errors show only then.
  bool showErrors = false;
  bool amountInvalid = false;

  int get duePaisa =>
      balance(totalPaisa: order.totalPaisa, paidPaisa: paidPaisa);

  bool get isValid => amountPaisa > 0 && !amountInvalid;

  /// "Full due" chip: the whole balance, as the final payment.
  void payFullDue() {
    amountPaisa = duePaisa;
    kind = PaymentKind.finalPayment;
    touch();
  }

  /// "Half" chip: half the balance, rounded to whole rupees.
  void payHalf() {
    amountPaisa = (duePaisa / 2 / 100).round() * 100;
    kind = paidPaisa > 0 ? PaymentKind.partial : PaymentKind.advance;
    touch();
  }

  /// Fills the fields the screenshot answered (PAY-04).
  void applyOcr(PaymentOcr r, String text) {
    detected = r;
    ocrText = text.isEmpty ? null : text;
    if (r.amountPaisa case final a?) {
      amountPaisa = a.value;
      amountInvalid = false;
    }
    if (r.transactionRef case final t?) transactionRef = t.value;
    if (r.paidAt case final d?) paidAt = d.value;
    if (r.method case final m?) method = m.value;
    touch();
  }

  /// Screenshot removed: forget what it said.
  void clearProof() {
    proofPath = null;
    detected = null;
    ocrText = null;
    touch();
  }

  void touch() => notifyListeners();

  Payment build({required DateTime now}) {
    final ref = transactionRef.trim();
    final text = note.trim();
    return Payment(
      id: id,
      businessId: order.businessId,
      orderId: order.id,
      customerId: order.customerId,
      amountPaisa: amountPaisa,
      method: method,
      kind: kind,
      transactionRef: ref.isEmpty ? null : ref,
      paidAt: paidAt,
      proofPath: proofPath,
      ocrText: ocrText,
      note: text.isEmpty ? null : text,
      createdAt: _createdAt ?? now,
      updatedAt: now,
    );
  }
}

/// What the screen opens with: the order, what's paid on it (without the
/// payment being edited), and that payment.
typedef PaymentSeed = ({Order order, int paidPaisa, Payment? existing});

/// Loads by order (new payment) or by payment id (edit). Null if gone.
final FutureProviderFamily<PaymentSeed?, ({String? orderId, String? paymentId})>
paymentSeedProvider = FutureProvider.autoDispose.family((ref, key) async {
  final payments = ref.watch(paymentRepositoryProvider);
  final existing = key.paymentId == null
      ? null
      : await payments.getById(key.paymentId!);
  final orderId = existing?.orderId ?? key.orderId;
  if (orderId == null) return null;
  final order = await ref.watch(orderRepositoryProvider).getById(orderId);
  if (order == null) return null;
  final others = [
    for (final p in await payments.watchForOrder(orderId).first)
      if (p.id != existing?.id) p,
  ];
  return (order: order, paidPaisa: paidAmount(others), existing: existing);
});
