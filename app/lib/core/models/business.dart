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
    DateTime? serverUpdatedAt,
    DateTime? deletedAt,
  }) = _Business;

  const Business._();

  /// A business is its own tenant.
  @override
  String get businessId => id;
}
