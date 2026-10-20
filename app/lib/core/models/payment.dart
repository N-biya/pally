import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/synced_model.dart';

part 'payment.freezed.dart';

/// Whether a payment's proof is still a file on this phone (not yet
/// uploaded); uploaded proofs hold the relative storage key
/// `{business_id}/{payment_id}.jpg` (SYNC-04).
bool isLocalProofPath(String? path) =>
    path != null && (path.startsWith('/') || path.contains(':'));

@freezed
abstract class Payment with _$Payment implements SyncedModel {
  const factory Payment({
    required String id,
    required String businessId,
    required String orderId,

    /// Always positive; refunds are marked by `kind`.
    required int amountPaisa,
    required PaymentMethod method,
    required PaymentKind kind,
    required DateTime paidAt,
    required DateTime createdAt,
    required DateTime updatedAt,
    String? customerId,
    String? transactionRef,
    String? proofPath,
    String? ocrText,
    String? note,
    DateTime? serverUpdatedAt,
    DateTime? deletedAt,
  }) = _Payment;
}
