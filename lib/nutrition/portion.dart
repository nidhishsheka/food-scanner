// Nutrients in an amount the user chooses, with % of the daily reference
// FSSAI uses for per-serve %RDA on labels. Pure Dart.

import 'nutrient.dart';
import 'nutrition_facts.dart';

/// FSSAI Labelling and Display Regulations 2020: per-serve %RDA is
/// calculated on 2000 kcal, 67 g total fat, 22 g saturated fat, 2 g trans
/// fat, 50 g added sugar and 2000 mg sodium (5 g salt) a day.
const fssaiDailyReference = <Nutrient, double>{
  Nutrient.energyKcal: 2000,
  Nutrient.fat: 67,
  Nutrient.saturatedFat: 22,
  Nutrient.transFat: 2,
  Nutrient.addedSugars: 50,
  Nutrient.sodium: 2000,
};

const _portionNutrients = [
  Nutrient.energyKcal,
  Nutrient.protein,
  Nutrient.carbohydrates,
  Nutrient.sugars,
  Nutrient.addedSugars,
  Nutrient.fat,
  Nutrient.saturatedFat,
  Nutrient.transFat,
  Nutrient.fibre,
  Nutrient.sodium,
];

class PortionLine {
  const PortionLine(this.nutrient, this.amount, this.percentOfDaily);

  final Nutrient nutrient;

  /// In the nutrient's canonical unit.
  final double amount;

  /// Null when FSSAI gives no daily reference for this nutrient.
  final double? percentOfDaily;
}

/// Nutrients in [grams] (or ml) of the product.
List<PortionLine> portionLines(
  NutritionFacts facts,
  double grams, {
  Set<Nutrient> invalid = const {},
}) => [
  for (final n in _portionNutrients)
    if (facts[n] != null && !invalid.contains(n))
      PortionLine(
        n,
        facts[n]! * grams / 100,
        fssaiDailyReference[n] == null
            ? null
            : facts[n]! * grams / 100 / fssaiDailyReference[n]! * 100,
      ),
];
