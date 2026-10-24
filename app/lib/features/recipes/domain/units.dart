import 'package:parchi/core/models/enums.dart';

/// [quantity] of [unit] in the unit's base (kg → g, l → ml); pieces stay.
({double amount, IngredientUnit unit}) toBaseUnit(
  double quantity,
  IngredientUnit unit,
) => switch (unit) {
  IngredientUnit.kg => (amount: quantity * 1000, unit: IngredientUnit.g),
  IngredientUnit.l => (amount: quantity * 1000, unit: IngredientUnit.ml),
  _ => (amount: quantity, unit: unit),
};

/// A base amount shown in the friendliest unit: 1500 g → 1.5 kg,
/// 250 ml → 250 ml.
({double amount, IngredientUnit unit}) readableUnit(
  double amount,
  IngredientUnit base,
) => switch (base) {
  IngredientUnit.g when amount >= 1000 => (
    amount: amount / 1000,
    unit: IngredientUnit.kg,
  ),
  IngredientUnit.ml when amount >= 1000 => (
    amount: amount / 1000,
    unit: IngredientUnit.l,
  ),
  _ => (amount: amount, unit: base),
};

/// `1.5`, `250`, `0.25`: at most two decimals, no trailing zeros.
String formatQuantity(double v) {
  final s = v.toStringAsFixed(2);
  return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
}
