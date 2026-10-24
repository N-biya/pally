import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/synced_model.dart';

part 'business.freezed.dart';

@freezed
abstract class Business with _$Business implements SyncedModel {
  const factory Business({
    required String id,
    required String name,
    required BusinessType type,
    required DateTime createdAt,
    required DateTime updatedAt,
    String? ownerName,
    String? whatsappPhone,
    @Default('PKR') String currency,
    @Default('Asia/Karachi') String timezone,
    @Default(0) int defaultDeliveryChargePaisa,
    @Default(<String, Object?>{}) Map<String, Object?> settings,
    @Default(60) int aiDailyQuota,

    /// Order page (WEB-01): `…/<publicSlug>`; set via `set_public_slug`.
    String? publicSlug,
    @Default(false) bool pageEnabled,
    DateTime? pagePausedUntil,

    /// `intro` (≤140 chars), `minNoticeHours`, `cutoff` ("HH:MM").
    @Default(<String, Object?>{}) Map<String, Object?> pageSettings,
    DateTime? serverUpdatedAt,
    DateTime? deletedAt,
  }) = _Business;

  const Business._();

  /// A business is its own tenant.
  @override
  String get businessId => id;
}
