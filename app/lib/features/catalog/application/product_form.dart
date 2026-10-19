import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/catalog.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/utils/money_input.dart';
import 'package:parchi/features/catalog/data/product_repository.dart';
import 'package:parchi/features/catalog/presentation/widgets/variant_rows.dart';
import 'package:uuid/uuid.dart';

extension ProductUnitLabel on ProductUnit {
  String label(AppLocalizations l10n) => switch (this) {
    ProductUnit.piece => l10n.unitPiece,
    ProductUnit.kg => l10n.unitKg,
    ProductUnit.lb => l10n.unitLb,
    ProductUnit.dozen => l10n.unitDozen,
    ProductUnit.set => l10n.unitSet,
    ProductUnit.suit => l10n.unitSuit,
    ProductUnit.box => l10n.unitBox,
    ProductUnit.custom => l10n.unitCustom,
  };
}

/// Loads a product for editing; null for `/catalog/new` or a missing id.
final FutureProviderFamily<ProductWithVariants?, String>
productForEditProvider = FutureProvider.family<ProductWithVariants?, String>((
  ref,
  id,
) async {
  if (id == Routes.newProductId) return null;
  return ref.watch(productRepositoryProvider).withVariants(id);
});

/// Editor state for CAT-03: text controllers, variant drafts and inline
/// errors. [validate] fills the errors; [build] makes the models.
class ProductForm {
  ProductForm(ProductWithVariants? existing)
    : original = existing?.product,
      id = existing?.product.id ?? const Uuid().v7(),
      name = TextEditingController(text: existing?.product.name),
      nameUr = TextEditingController(text: existing?.product.nameUr),
      unitLabel = TextEditingController(text: existing?.product.unitLabel),
      price = TextEditingController(
        text: existing == null
            ? ''
            : moneyInputText(existing.product.basePricePaisa),
      ),
      description = TextEditingController(text: existing?.product.description),
      capacity = TextEditingController(
        text: _capacityText(existing?.product.dailyCapacity),
      ),
      unit = existing?.product.unit ?? ProductUnit.piece,
      aliases = [...?existing?.product.aliases],
      active = existing?.product.isActive ?? true,
      imagePath = existing?.product.imagePath,
      variants = [
        for (final v in existing?.variants ?? const <ProductVariant>[])
          VariantDraft(
            id: v.id,
            name: v.name,
            price: moneyInputText(v.pricePaisa),
          ),
      ];

  final Product? original;
  final String id;
  final TextEditingController name;
  final TextEditingController nameUr;
  final TextEditingController unitLabel;
  final TextEditingController price;
  final TextEditingController description;
  final TextEditingController capacity;
  ProductUnit unit;
  List<String> aliases;
  bool active;
  String? imagePath;
  final List<VariantDraft> variants;

  String? nameError;
  String? unitLabelError;
  String? priceError;
  String? capacityError;

  bool get isNew => original == null;

  static String _capacityText(double? v) =>
      v == null ? '' : (v == v.roundToDouble() ? '${v.round()}' : '$v');

  void addVariant() => variants.add(VariantDraft(id: const Uuid().v7()));

  /// Fills the inline errors; true when the form can be saved.
  bool validate(AppLocalizations l10n) {
    final n = name.text.trim();
    nameError = n.isEmpty
        ? l10n.errNameRequired
        : (n.length > ProductRules.maxName ? l10n.errNameTooLong : null);
    unitLabelError = unit == ProductUnit.custom && unitLabel.text.trim().isEmpty
        ? l10n.errUnitLabel
        : null;
    priceError =
        price.text.trim().isEmpty || parseMoneyInput(price.text) != null
        ? null
        : l10n.moneyInvalid;
    capacityError =
        capacity.text.trim().isEmpty ||
            (double.tryParse(capacity.text.trim()) ?? -1) > 0
        ? null
        : l10n.errNumber;
    for (final v in variants) {
      v
        ..nameError = v.name.text.trim().isEmpty ? l10n.errVariantName : null
        ..priceError = parseMoneyInput(v.price.text) == null
            ? l10n.moneyInvalid
            : null;
    }
    return nameError == null &&
        unitLabelError == null &&
        priceError == null &&
        capacityError == null &&
        variants.every((v) => v.nameError == null && v.priceError == null);
  }

  /// Models to save; call after [validate] returned true.
  (Product, List<ProductVariant>) build({
    required String businessId,
    required DateTime now,
    required int sortOrder,
  }) {
    String? opt(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final base =
        original ??
        Product(
          id: id,
          businessId: businessId,
          name: '',
          sortOrder: sortOrder,
          createdAt: now,
          updatedAt: now,
        );
    final product = base.copyWith(
      name: name.text.trim(),
      nameUr: opt(nameUr),
      unit: unit,
      unitLabel: unit == ProductUnit.custom ? opt(unitLabel) : null,
      basePricePaisa: parseMoneyInput(price.text) ?? 0,
      description: opt(description),
      dailyCapacity: double.tryParse(capacity.text.trim()),
      aliases: aliases,
      isActive: active,
      imagePath: imagePath,
    );
    final vs = [
      for (final v in variants)
        ProductVariant(
          id: v.id,
          businessId: businessId,
          productId: product.id,
          name: v.name.text.trim(),
          pricePaisa: parseMoneyInput(v.price.text)!,
          createdAt: now,
          updatedAt: now,
        ),
    ];
    return (product, vs);
  }

  void dispose() {
    for (final c in [name, nameUr, unitLabel, price, description, capacity]) {
      c.dispose();
    }
    for (final v in variants) {
      v.dispose();
    }
  }
}
