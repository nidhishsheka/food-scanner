import 'package:food_scanner/nutrition/normalize.dart';
import 'package:food_scanner/nutrition/nutrient.dart';
import 'package:food_scanner/nutrition/nutrition_facts.dart';

/// Builds normalised facts from per-100 g values in canonical units.
NutritionFacts facts(
  Map<Nutrient, double> values, {
  Basis basis = Basis.per100g,
  ValueSource source = ValueSource.manual,
  bool verified = true,
  double? servingSize,
  String? servingUnit,
  double? fvlPercent,
  int? nonNutritiveSweeteners,
}) => normalize(
  NutritionInput(
    basis: basis,
    servingSize: servingSize,
    servingUnit: servingUnit,
    fvlPercent: fvlPercent,
    nonNutritiveSweeteners: nonNutritiveSweeteners,
    nutrients: [
      for (final e in values.entries)
        RawNutrient(
          nutrient: e.key,
          value: e.value,
          unit: e.key.unit,
          per: basis,
          source: source,
          verified: verified,
        ),
    ],
  ),
);

/// A typical complete biscuit label, per 100 g.
const biscuit = <Nutrient, double>{
  Nutrient.energyKcal: 480,
  Nutrient.protein: 7,
  Nutrient.carbohydrates: 70,
  Nutrient.sugars: 25,
  Nutrient.addedSugars: 22,
  Nutrient.fat: 19,
  Nutrient.saturatedFat: 9,
  Nutrient.transFat: 0.1,
  Nutrient.fibre: 2,
  Nutrient.sodium: 350,
};
