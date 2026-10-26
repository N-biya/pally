import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/synced_model.dart';

part 'catalog.freezed.dart';

@freezed
abstract class Product with _$Product implements SyncedModel {
  const factory Product({
    required String id,
    required String businessId,
    required String name,
    required DateTime createdAt,
    required DateTime updatedAt,
    String? nameUr,
    String? description,
    @Default(ProductUnit.piece) ProductUnit unit,
    String? unitLabel,
    @Default(0) int basePricePaisa,
    @Default(<String>[]) List<String> aliases,
    double? dailyCapacity,
    String? imagePath,
    @Default(true) bool isActive,
    @Default(0) int sortOrder,

    /// Shown on the order page (WEB-01).
    @Default(false) bool isPublic,

    /// Storage key of the uploaded picture (order page).
    String? publicImagePath,
    DateTime? serverUpdatedAt,
    DateTime? deletedAt,
  }) = _Product;
}

@freezed
abstract class ProductVariant with _$ProductVariant implements SyncedModel {
  const factory ProductVariant({
    required String id,
    required String businessId,
    required String productId,
    required String name,
    required int pricePaisa,
    required DateTime createdAt,
    required DateTime updatedAt,
    @Default(true) bool isActive,
    @Default(0) int sortOrder,
    DateTime? serverUpdatedAt,
    DateTime? deletedAt,
  }) = _ProductVariant;
}
