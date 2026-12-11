// "What's good" and "what to watch". Pure Dart.
//
// Every insight comes from a number on the label or a word in the
// ingredients, checked against a published reference, and says which.
// Rules and references: docs/INSIGHTS_SPEC.md.

import '../ingredients/analysis.dart';
import '../nutrition/category.dart';
import '../nutrition/explain.dart' show formatNumber;
import '../nutrition/grading.dart';
import '../nutrition/india_flags.dart';
import '../nutrition/nutriscore_2023.dart';
import '../nutrition/nutrient.dart';
import '../nutrition/nutrition_facts.dart';
import '../nutrition/portion.dart';
import '../nutrition/validation.dart';

const insightsVersion = 'insights-0.1';

enum InsightKind { watch, good, info }

/// Short names for the references insights cite.
abstract final class InsightReference {
  static const icmr = 'ICMR-NIN 2024 reference level (provisional)';
  static const fssaiClaims = 'FSSAI Advertising and Claims Regulations 2018';
  static const nutriScore = 'Nutri-Score 2023';
  static const efsa = 'EFSA re-evaluation (via Open Food Facts)';
  static const label = 'The label itself';
  static const dgi = 'ICMR-NIN Dietary Guidelines for Indians 2024';
  static const who = 'WHO';
  static const fssaiLabelling = 'FSSAI Labelling and Display Regulations 2020';
}

class Insight {
  const Insight({
    required this.id,
    required this.kind,
    required this.title,
    required this.detail,
    required this.reference,
  });

  final String id;
  final InsightKind kind;
  final String title;

  /// The numbers or words behind it.
  final String detail;
  final String reference;

  @override
  String toString() => '${kind.name}:$id';
}

String _g(double v, String unit) => '${formatNumber(v)} $unit';

/// Builds insights from the nutrition data, its grade and (optionally) the
/// ingredient analysis. Good items are capped at [maxGood].
List<Insight> buildInsights({
  required NutritionFacts facts,
  required GradeResult grade,
  IngredientAnalysis? ingredients,
  double? packSize,
  String? packUnit,
  int maxGood = 4,
}) {
  final invalid = invalidNutrients(grade.issues);
  double? v(Nutrient n) => invalid.contains(n) ? null : facts[n];
  final cat = grade.category.category;
  final liquid = cat.isBeverage || facts.isLiquid;
  final per = liquid ? 'per 100 ml' : 'per 100 g';
  final watch = <Insight>[];
  final good = <Insight>[];
  final info = <Insight>[];

  // --- India reference levels.
  for (final f in grade.indiaFlags) {
    if (!f.exceeded) continue;
    watch.add(
      Insight(
        id: 'india_${f.id.name}',
        kind: InsightKind.watch,
        title: switch (f.id) {
          IndiaFlagId.highSalt => 'High in salt',
          IndiaFlagId.highAddedSugar => 'High in added sugar',
          IndiaFlagId.highEnergy => 'High in calories',
        },
        detail:
            '${_g(f.value!, f.id.unit)} $per, above the reference level of '
            '${formatNumber(f.threshold, decimals: 3)} ${f.id.unit}.',
        reference: InsightReference.icmr,
      ),
    );
  }

  // --- Fats.
  final sat = v(Nutrient.saturatedFat);
  if (sat != null && sat > 5 && cat != ScoringCategory.water) {
    final points = grade.breakdown?.component(ComponentId.saturatedFat);
    watch.add(
      Insight(
        id: 'high_saturated_fat',
        kind: InsightKind.watch,
        title: 'High in saturated fat',
        detail:
            '${_g(sat, 'g')} $per, more than 5 g'
            '${points == null ? '' : ' (${points.points} of ${points.maxPoints} points in the grade)'}.',
        reference: InsightReference.nutriScore,
      ),
    );
  }
  final trans = v(Nutrient.transFat);
  if (trans != null && trans >= 0.2) {
    watch.add(
      Insight(
        id: 'trans_fat',
        kind: InsightKind.watch,
        title: 'Contains trans fat',
        detail:
            '${_g(trans, 'g')} $per. Only products under 0.2 g may claim '
            'to be trans fat free.',
        reference: InsightReference.fssaiClaims,
      ),
    );
  }
  if (ingredients?.hydrogenatedFat ?? false) {
    watch.add(
      const Insight(
        id: 'hydrogenated_fat',
        kind: InsightKind.watch,
        title: 'Made with hydrogenated fat',
        detail:
            'The ingredients list hydrogenated fat (vanaspati), the main '
            'source of industrial trans fat.',
        reference: InsightReference.who,
      ),
    );
  }

  // --- Sugar claims vs ingredients.
  final added = v(Nutrient.addedSugars);
  final sugarNames = ingredients?.sugarNames ?? const <String>[];
  if (added == 0 && sugarNames.isNotEmpty) {
    watch.add(
      Insight(
        id: 'added_sugar_conflict',
        kind: InsightKind.watch,
        title: 'Says 0 g added sugar, but lists sugars',
        detail: 'Ingredients include ${sugarNames.join(', ')}. Check the pack.',
        reference: InsightReference.label,
      ),
    );
  }

  // --- Good: FSSAI claim levels.
  final fibre = v(Nutrient.fibre);
  if (fibre != null) {
    if (!liquid && fibre >= 6) {
      good.add(
        Insight(
          id: 'high_fibre',
          kind: InsightKind.good,
          title: 'High in fibre',
          detail: '${_g(fibre, 'g')} $per (6 g or more).',
          reference: InsightReference.fssaiClaims,
        ),
      );
    } else if (fibre >= (liquid ? 1.5 : 3)) {
      good.add(
        Insight(
          id: 'source_of_fibre',
          kind: InsightKind.good,
          title: 'Source of fibre',
          detail: '${_g(fibre, 'g')} $per (${liquid ? '1.5' : '3'} g or more).',
          reference: InsightReference.fssaiClaims,
        ),
      );
    }
  }
  final protein = v(Nutrient.protein);
  if (protein != null) {
    // 10% / 20% of a 50 g daily reference per 100 g; half that per 100 ml.
    final source = liquid ? 2.5 : 5.0;
    final high = liquid ? 5.0 : 10.0;
    if (protein >= high) {
      good.add(
        Insight(
          id: 'high_protein',
          kind: InsightKind.good,
          title: 'High in protein',
          detail: '${_g(protein, 'g')} $per (${formatNumber(high)} g or more).',
          reference: InsightReference.fssaiClaims,
        ),
      );
    } else if (protein >= source) {
      good.add(
        Insight(
          id: 'source_of_protein',
          kind: InsightKind.good,
          title: 'Source of protein',
          detail:
              '${_g(protein, 'g')} $per (${formatNumber(source)} g or more).',
          reference: InsightReference.fssaiClaims,
        ),
      );
    }
  }
  if (ingredients?.wholeGrainFirst ?? false) {
    good.add(
      Insight(
        id: 'whole_grain_first',
        kind: InsightKind.good,
        title: 'Main ingredient is a whole grain',
        detail: '${ingredients!.firstIngredient} comes first.',
        reference: InsightReference.dgi,
      ),
    );
  }
  if (added == 0 && sugarNames.isEmpty) {
    good.add(
      Insight(
        id: 'no_added_sugar',
        kind: InsightKind.good,
        title: 'No added sugar',
        detail: ingredients == null
            ? 'The label declares 0 g added sugar.'
            : 'Declared 0 g, and no sugars in the ingredients.',
        reference: InsightReference.label,
      ),
    );
  }
  final fvl = facts.fvlPercent;
  if (fvl != null && fvl >= 40) {
    good.add(
      Insight(
        id: 'fruit_veg_legumes',
        kind: InsightKind.good,
        title: 'Mostly fruit, vegetables or legumes',
        detail: 'About ${formatNumber(fvl)}% of the product.',
        reference: InsightReference.nutriScore,
      ),
    );
  }
  final sugars = v(Nutrient.sugars);
  if (sugars != null &&
      cat != ScoringCategory.water &&
      cat != ScoringCategory.fatsOilsNutsSeeds &&
      sugars <= (liquid ? 2.5 : 5)) {
    good.add(
      Insight(
        id: 'low_sugar',
        kind: InsightKind.good,
        title: 'Low in sugar',
        detail: '${_g(sugars, 'g')} $per (${liquid ? '2.5' : '5'} g or less).',
        reference: InsightReference.fssaiClaims,
      ),
    );
  }
  final sodium = v(Nutrient.sodium);
  if (sodium != null && cat != ScoringCategory.water && sodium <= 120) {
    good.add(
      Insight(
        id: 'low_salt',
        kind: InsightKind.good,
        title: 'Low in salt',
        detail: '${_g(sodium, 'mg')} sodium $per (120 mg or less).',
        reference: InsightReference.fssaiClaims,
      ),
    );
  }
  final fat = v(Nutrient.fat);
  final kcal = v(Nutrient.energyKcal);
  if (!cat.isBeverage) {
    if (fat != null && fat <= (liquid ? 1.5 : 3)) {
      good.add(
        Insight(
          id: 'low_fat',
          kind: InsightKind.good,
          title: 'Low in fat',
          detail: '${_g(fat, 'g')} $per (${liquid ? '1.5' : '3'} g or less).',
          reference: InsightReference.fssaiClaims,
        ),
      );
    } else if (sat != null &&
        sat <= (liquid ? 0.75 : 1.5) &&
        (kcal == null || kcal == 0 || sat * 9 / kcal <= 0.10)) {
      good.add(
        Insight(
          id: 'low_saturated_fat',
          kind: InsightKind.good,
          title: 'Low in saturated fat',
          detail:
              '${_g(sat, 'g')} $per (${liquid ? '0.75' : '1.5'} g or less, '
              'and 10% of energy or less).',
          reference: InsightReference.fssaiClaims,
        ),
      );
    }
  }

  // --- Worth knowing.
  if (ingredients != null) {
    if (ingredients.hasNonNutritiveSweetener) {
      final names = [
        for (final a in ingredients.additives)
          if (a.additive?.nonNutritiveSweetener ?? false)
            '${a.additive!.name} (${a.ins})',
      ];
      info.add(
        Insight(
          id: 'sweeteners',
          kind: InsightKind.info,
          title: 'Contains non-nutritive sweeteners',
          detail: names.join(', '),
          reference: InsightReference.label,
        ),
      );
    }
    final risky = ingredients.overexposureRisk;
    if (risky.isNotEmpty) {
      info.add(
        Insight(
          id: 'additive_intake',
          kind: InsightKind.info,
          title: risky.length == 1
              ? 'An additive with an intake caution'
              : 'Additives with an intake caution',
          detail:
              '${[for (final a in risky) '${a.additive!.name} (${a.ins})'].join(', ')}: '
              'EFSA found some people may exceed the acceptable daily intake '
              'when eating a lot of foods that contain it.',
          reference: InsightReference.efsa,
        ),
      );
    }
    if (ingredients.refinedFlourFirst) {
      info.add(
        Insight(
          id: 'refined_flour_first',
          kind: InsightKind.info,
          title: 'Main ingredient is refined flour',
          detail:
              '${ingredients.firstIngredient} comes first. Whole grains are '
              'recommended over refined ones.',
          reference: InsightReference.dgi,
        ),
      );
    }
    if (ingredients.palmOil) {
      info.add(
        const Insight(
          id: 'palm_oil',
          kind: InsightKind.info,
          title: 'Contains palm oil',
          detail: 'Palm oil is high in saturated fat.',
          reference: InsightReference.label,
        ),
      );
    }
    if (ingredients.additives.length >= 5) {
      info.add(
        Insight(
          id: 'many_additives',
          kind: InsightKind.info,
          title: 'Contains ${ingredients.additives.length} additives',
          detail: 'Listed under Ingredients.',
          reference: InsightReference.label,
        ),
      );
    }
  }

  // --- Small packs labelled as several servings.
  final serving = facts.servingSize;
  if (packSize != null &&
      serving != null &&
      serving > 0 &&
      packSize <= (liquid ? 250 : 100) &&
      packSize / serving >= 2) {
    final whole = portionLines(facts, packSize, invalid: invalid);
    final parts = [
      for (final l in whole)
        if (l.nutrient == Nutrient.energyKcal)
          '${l.amount.round()} kcal'
        else if (l.nutrient == Nutrient.sugars)
          '${formatNumber(l.amount, decimals: 1)} g sugar'
        else if (l.nutrient == Nutrient.sodium)
          '${l.amount.round()} mg sodium',
    ];
    info.add(
      Insight(
        id: 'pack_servings',
        kind: InsightKind.info,
        title:
            'This ${formatNumber(packSize)} ${packUnit ?? (liquid ? 'ml' : 'g')} '
            'pack counts as ${formatNumber(packSize / serving, decimals: 1)} servings',
        detail: parts.isEmpty
            ? 'Serving size: ${formatNumber(serving)} ${facts.servingUnit ?? 'g'}.'
            : 'The whole pack: ${parts.join(', ')}.',
        reference: InsightReference.fssaiLabelling,
      ),
    );
  }

  return [...watch, ...good.take(maxGood), ...info];
}
