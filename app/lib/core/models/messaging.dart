import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/synced_model.dart';

part 'messaging.freezed.dart';

@freezed
abstract class MessageTemplate with _$MessageTemplate implements SyncedModel {
  const factory MessageTemplate({
    required String id,
    required String businessId,
    required TemplateKind kind,

    /// `en`, `ur` or `ur_roman`.
    required String language,
    required String title,
    required String body,
    required DateTime createdAt,
    required DateTime updatedAt,
    @Default(false) bool isDefault,
    DateTime? serverUpdatedAt,
    DateTime? deletedAt,
  }) = _MessageTemplate;
}

@freezed
abstract class MessageLogEntry with _$MessageLogEntry implements SyncedModel {
  const factory MessageLogEntry({
    required String id,
    required String businessId,

    /// When WhatsApp was opened (sending can't be confirmed).
    required DateTime openedAt,
    required DateTime createdAt,
    required DateTime updatedAt,
    String? orderId,
    String? customerId,
    TemplateKind? templateKind,
    DateTime? serverUpdatedAt,
    DateTime? deletedAt,
  }) = _MessageLogEntry;
}
