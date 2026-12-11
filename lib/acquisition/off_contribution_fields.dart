// What gets sent when a user shares a label with Open Food Facts.
// Pure Dart, so the exact payload can be tested and shown to the user.

import '../nutrition/nutrient.dart';
import 'observation.dart';

/// Open Food Facts nutrient ids.
const offNutrientIds = <Nutrient, String>{
  Nutrient.energyKcal: 'energy-kcal',
  Nutrient.energyKj: 'energy-kj',
  Nutrient.fat: 'fat',
  Nutrient.saturatedFat: 'saturated-fat',
  Nutrient.transFat: 'trans-fat',
  Nutrient.carbohydrates: 'carbohydrates',
  Nutrient.sugars: 'sugars',
  Nutrient.addedSugars: 'added-sugars',
  Nutrient.fibre: 'fiber',
  Nutrient.protein: 'proteins',
  Nutrient.salt: 'salt',
  Nutrient.sodium: 'sodium',
};

String _n(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

/// Whether this observation can be shared: it was entered or read from a
/// label by the user (not downloaded from Open Food Facts) and has a barcode.
bool canContribute(Observation o) =>
    o.source != ValueSource.off && o.barcode != null && o.nutrients.isNotEmpty;

/// Form fields for the Open Food Facts write API (v2, `product_jqm2.pl`).
/// Only values the user confirmed from the label are sent; nothing derived.
Map<String, String> contributionFields(
  Observation o, {
  required String appVersion,
}) {
  final perServing = o.nutrients.any((n) => n.per == Basis.perServing);
  final serving = o.servingSize;
  return {
    'code': o.barcode!,
    'lang': 'en',
    if (o.productName != null) 'product_name': o.productName!,
    if (o.brand != null) 'brands': o.brand!,
    if (o.packSize != null)
      'quantity': '${_n(o.packSize!)} ${o.packUnit ?? 'g'}',
    if (serving != null)
      'serving_size': '${_n(serving)} ${o.servingUnit ?? 'g'}',
    'nutrition_data_per': perServing ? 'serving' : '100g',
    for (final n in o.nutrients)
      if (offNutrientIds[n.nutrient] != null) ...{
        'nutriment_${offNutrientIds[n.nutrient]}': _n(n.value),
        'nutriment_${offNutrientIds[n.nutrient]}_unit': n.unit,
      },
    if (o.ingredientsText != null) 'ingredients_text_en': o.ingredientsText!,
    'add_countries': 'India',
    'app_name': 'FoodScanner',
    'app_version': appVersion,
    'comment':
        'Nutrition label entered and checked by a user of the FoodScanner app.',
  };
}
