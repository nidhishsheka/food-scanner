import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/ingredients/analysis.dart';
import 'package:food_scanner/insights/insights.dart';
import 'package:food_scanner/nutrition/category.dart';
import 'package:food_scanner/nutrition/grading.dart';
import 'package:food_scanner/nutrition/nutrient.dart';
import 'package:food_scanner/nutrition/portion.dart';

import '../ingredients/ingredients_test.dart' show glucoseBiscuit;
import '../nutrition/test_helpers.dart';

List<Insight> insightsFor(
  Map<Nutrient, double> values, {
  ScoringCategory category = ScoringCategory.general,
  Basis basis = Basis.per100g,
  String? ingredients,
  double? servingSize,
  double? packSize,
}) {
  final f = facts(values, basis: basis, servingSize: servingSize);
  return buildInsights(
    facts: f,
    grade: gradeProduct(f, CategoryDecision(category, CategorySource.user)),
    ingredients: ingredients == null ? null : analyzeIngredients(ingredients),
    packSize: packSize,
  );
}

Set<String> ids(List<Insight> list, [InsightKind? kind]) => {
  for (final i in list)
    if (kind == null || i.kind == kind) i.id,
};

void main() {
  test('cream biscuit: what to watch, then what is good', () {
    final list = insightsFor(biscuit, ingredients: glucoseBiscuit);
    expect(ids(list, InsightKind.watch), {
      'india_highSalt',
      'india_highAddedSugar',
      'india_highEnergy',
      'high_saturated_fat',
    });
    expect(ids(list, InsightKind.good), {
      'source_of_protein',
      'whole_grain_first',
    });
    expect(ids(list, InsightKind.info), {
      'additive_intake', // INS 223, sodium metabisulphite
      'palm_oil',
      'many_additives',
    });
    expect(
      list.firstWhere((i) => i.id == 'additive_intake').detail,
      startsWith('Sodium metabisulphite (INS 223)'),
    );
    // Watch items come first.
    expect(list.first.kind, InsightKind.watch);

    final salt = list.firstWhere((i) => i.id == 'india_highSalt');
    expect(salt.title, 'High in salt');
    expect(
      salt.detail,
      '0.88 g per 100 g, above the reference level of 0.625 g.',
    );
    expect(salt.reference, InsightReference.icmr);
    final sat = list.firstWhere((i) => i.id == 'high_saturated_fat');
    expect(sat.detail, contains('8 of 10 points'));
  });

  test('oats: good on fibre, protein, sugar and salt', () {
    final list = insightsFor(const {
      Nutrient.energyKcal: 389,
      Nutrient.protein: 13.2,
      Nutrient.carbohydrates: 66,
      Nutrient.sugars: 1,
      Nutrient.addedSugars: 0,
      Nutrient.fat: 7,
      Nutrient.saturatedFat: 1.2,
      Nutrient.fibre: 10,
      Nutrient.sodium: 6,
    }, ingredients: 'Rolled oats (100%)');
    final good = ids(list, InsightKind.good);
    expect(good, hasLength(4)); // capped
    expect(
      good,
      containsAll(<String>['high_fibre', 'high_protein', 'whole_grain_first']),
    );
    expect(ids(list, InsightKind.watch), {'india_highEnergy'});
  });

  test('cola: added sugar per 100 ml; no "low fat" noise for drinks', () {
    final list = insightsFor(
      const {
        Nutrient.energyKcal: 42,
        Nutrient.sugars: 10.6,
        Nutrient.addedSugars: 10.6,
        Nutrient.fat: 0,
        Nutrient.saturatedFat: 0,
        Nutrient.protein: 0,
        Nutrient.sodium: 10,
      },
      category: ScoringCategory.beverage,
      basis: Basis.per100ml,
      ingredients:
          'Carbonated Water, Sugar, Acidity Regulator (338), '
          'Natural Colour (150d), Caffeine',
    );
    expect(ids(list, InsightKind.watch), {'india_highAddedSugar'});
    final sugar = list.first;
    expect(sugar.detail, contains('per 100 ml'));
    expect(ids(list), isNot(contains('low_fat')));
    expect(ids(list), isNot(contains('low_saturated_fat')));
    expect(ids(list, InsightKind.good), {'low_salt'});
  });

  test('diet cola: sweeteners and an EFSA intake caution', () {
    final list = insightsFor(
      const {
        Nutrient.energyKcal: 0.4,
        Nutrient.sugars: 0,
        Nutrient.addedSugars: 0,
        Nutrient.saturatedFat: 0,
        Nutrient.protein: 0,
        Nutrient.sodium: 12,
      },
      category: ScoringCategory.beverage,
      basis: Basis.per100ml,
      ingredients:
          'Carbonated water, acidity regulators (330, 331), '
          'sweeteners (955, 950), preservative (211)',
    );
    expect(ids(list, InsightKind.info), {
      'sweeteners',
      'additive_intake',
      'many_additives', // 330, 331, 955, 950, 211
    });
    final sweet = list.firstWhere((i) => i.id == 'sweeteners');
    expect(sweet.detail, contains('Sucralose (INS 955)'));
    expect(ids(list, InsightKind.good), contains('no_added_sugar'));
  });

  test('"0 g added sugar" with sugar in the ingredients is flagged', () {
    final list = insightsFor(const {
      Nutrient.sugars: 20,
      Nutrient.addedSugars: 0,
    }, ingredients: 'Dates, Jaggery, Almonds');
    expect(ids(list, InsightKind.watch), contains('added_sugar_conflict'));
    expect(ids(list), isNot(contains('no_added_sugar')));
  });

  test('trans fat and hydrogenated fat', () {
    final list = insightsFor(const {
      Nutrient.fat: 25,
      Nutrient.saturatedFat: 12,
      Nutrient.transFat: 0.5,
    }, ingredients: 'Maida, Hydrogenated vegetable fat, Sugar');
    expect(
      ids(list, InsightKind.watch),
      containsAll(<String>['trans_fat', 'hydrogenated_fat']),
    );
    expect(ids(list, InsightKind.info), contains('refined_flour_first'));
  });

  test('a small pack labelled as several servings', () {
    final list = insightsFor(
      const {
        Nutrient.energyKcal: 540,
        Nutrient.sugars: 2,
        Nutrient.sodium: 700,
      },
      servingSize: 20,
      packSize: 52,
    );
    final note = list.firstWhere((i) => i.id == 'pack_servings');
    expect(note.title, 'This 52 g pack counts as 2.6 servings');
    expect(note.detail, 'The whole pack: 281 kcal, 1 g sugar, 364 mg sodium.');
    // Large packs: no note.
    expect(
      ids(
        insightsFor(
          const {Nutrient.energyKcal: 540},
          servingSize: 20,
          packSize: 200,
        ),
      ),
      isNot(contains('pack_servings')),
    );
  });

  test('portion lines use the FSSAI daily reference', () {
    final f = facts(biscuit);
    final lines = portionLines(f, 25);
    final energy = lines.firstWhere((l) => l.nutrient == Nutrient.energyKcal);
    expect(energy.amount, 120);
    expect(energy.percentOfDaily, 6);
    final sodium = lines.firstWhere((l) => l.nutrient == Nutrient.sodium);
    expect(sodium.amount, 87.5);
    expect(sodium.percentOfDaily, closeTo(4.375, 1e-9));
    final protein = lines.firstWhere((l) => l.nutrient == Nutrient.protein);
    expect(protein.percentOfDaily, isNull);
    expect(fssaiDailyReference[Nutrient.addedSugars], 50);
  });
}
