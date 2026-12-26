import '../ingredients/analysis.dart';
import '../nutrition/explain.dart' show formatNumber;
import '../nutrition/nutrient.dart';
import '../nutrition/nutrition_facts.dart';

List<String> packagingContext(
  IngredientAnalysis? a,
  NutritionFacts facts,
  double? pack,
  String? unit,
) {
  final notes = <String>[];
  if (a != null && a.sugarNames.length > 1) {
    notes.add(
      'Multiple possible sweetening ingredients: ${a.sugarNames.join(", ")}. The list alone cannot establish intent.',
    );
    final names = RegExp(
      r'^(?:sugar|glucose syrup|invert sugar syrup|honey|jaggery|sucrose|dextrose|fructose|corn syrup|cane sugar|brown sugar|liquid glucose|date syrup)$',
      caseSensitive: false,
    );
    final listed = a.ingredients.where((i) => names.hasMatch(i.name)).toList();
    final total = listed.fold<double>(0, (v, i) => v + (i.percent ?? 0));
    if (listed.length > 1 &&
        listed.every((i) => i.percent != null) &&
        total > 0 &&
        total <= 100) {
      notes.add(
        '${listed.map((i) => i.text).join(" + ")} = ${formatNumber(total)}% by declared ingredient weight. Syrups may contain water. Use the panel for grams of sugar.',
      );
    }
  }
  final size = facts.servingSize;
  if (pack != null &&
      size != null &&
      size > 0 &&
      pack > size &&
      unit == facts.servingUnit &&
      unit == (facts.isLiquid ? 'ml' : 'g')) {
    notes.add(
      'One pack contains ${formatNumber(pack / size)} labelled servings. Compare the portion you eat.',
    );
  }
  for (final n in [
    Nutrient.energyKcal,
    Nutrient.addedSugars,
    Nutrient.sodium,
  ]) {
    final v = facts[n];
    if (v != null &&
        pack != null &&
        pack > 0 &&
        unit == (facts.isLiquid ? 'ml' : 'g') &&
        facts.values[n]?.isUnverifiedExtraction == false) {
      notes.add(
        '${n.label} · ${formatNumber(v)} ${n.unit} per 100 $unit · ${formatNumber(v * pack / 100)} ${n.unit} per pack',
      );
    }
  }
  return notes;
}
