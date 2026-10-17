import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:parchi/core/models/synced_model.dart';

part 'customer.freezed.dart';

@freezed
abstract class Customer with _$Customer implements SyncedModel {
  const factory Customer({
    required String id,
    required String businessId,
    required String name,
    required DateTime createdAt,
    required DateTime updatedAt,

    /// E.164, e.g. `+923001234567`.
    String? phone,
    String? notes,
    DateTime? serverUpdatedAt,
    DateTime? deletedAt,
  }) = _Customer;
}

@freezed
abstract class CustomerAddress with _$CustomerAddress implements SyncedModel {
  const factory CustomerAddress({
    required String id,
    required String businessId,
    required String customerId,
    required String addressText,
    required DateTime createdAt,
    required DateTime updatedAt,
    String? label,
    String? area,
    String? mapsUrl,
    @Default(false) bool isDefault,
    DateTime? serverUpdatedAt,
    DateTime? deletedAt,
  }) = _CustomerAddress;
}
