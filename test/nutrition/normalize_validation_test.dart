import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/nutrition/normalize.dart';
import 'package:food_scanner/nutrition/nutrient.dart';
import 'package:food_scanner/nutrition/nutrition_facts.dart';
import 'package:food_scanner/nutrition/validation.dart';

import 'test_helpers.dart';

RawNutrient raw(
  Nutrient n,
  double v,
  String unit, {
  Basis per = Basis.per100g,
}) => RawNutrient(
  nutrient: n,
  value: v,
  unit: unit,
  per: per,
  source: ValueSource.manual,
);

Set<String> codes(List<ValidationIssue> issues) =>
    issues.map((i) => i.code).toSet();

void main() {
  group('normalize', () {
    test('kcal fills in kJ and sodium fills in salt', () {
      final f = normalize(
        NutritionInput(
          basis: Basis.per100g,
          nutrients: [
            raw(Nutrient.energyKcal, 100, 'kcal'),
            raw(Nutrient.sodium, 80, 'mg'),
          ],
        ),
      );
      expect(f[Nutrient.energyKj], 418.4);
      expect(f.values[Nutrient.energyKj]!.derivedFrom, Nutrient.energyKcal);
      expect(f[Nutrient.salt], 0.2); // exact, no floating-point noise
      expect(f.values[Nutrient.salt]!.derivedFrom, Nutrient.sodium);
    });

    test('salt fills in sodium in mg', () {
      final f = normalize(
        NutritionInput(
          basis: Basis.per100g,
          nutrients: [raw(Nutrient.salt, 1.5, 'g')],
        ),
      );
      expect(f[Nutrient.sodium], 600);
    });

    test('sodium declared in g is converted to mg', () {
      final f = normalize(
        NutritionInput(
          basis: Basis.per100g,
          nutrients: [raw(Nutrient.sodium, 0.35, 'g')],
        ),
      );
      expect(f[Nutrient.sodium], 350);
      expect(f[Nutrient.salt], 0.875);
    });

    test('energy given in the other unit goes to the right nutrient', () {
      final f = normalize(
        NutritionInput(
          basis: Basis.per100g,
          nutrients: [raw(Nutrient.energyKj, 200, 'kcal')],
        ),
      );
      expect(f[Nutrient.energyKcal], 200);
      expect(f.values[Nutrient.energyKcal]!.derivedFrom, isNull);
    });

    test('per-serving values are converted to per 100 g', () {
      final f = normalize(
        NutritionInput(
          basis: Basis.per100g,
          servingSize: 30,
          servingUnit: 'g',
          nutrients: [
            raw(Nutrient.sugars, 9, 'g', per: Basis.perServing),
            raw(Nutrient.protein, 2.1, 'g', per: Basis.perServing),
          ],
        ),
      );
      expect(f[Nutrient.sugars], 30);
      expect(f[Nutrient.protein], 7);
      expect(f.values[Nutrient.sugars]!.fromServing, isTrue);
      expect(f.perServing(Nutrient.sugars), 9);
    });

    test('per-100 values win over per-serving values', () {
      final f = normalize(
        NutritionInput(
          basis: Basis.per100g,
          servingSize: 30,
          nutrients: [
            raw(Nutrient.sugars, 9, 'g', per: Basis.perServing),
            raw(Nutrient.sugars, 31, 'g'),
          ],
        ),
      );
      expect(f[Nutrient.sugars], 31);
    });

    test('per-serving values without a serving size are dropped', () {
      final f = normalize(
        NutritionInput(
          basis: Basis.per100g,
          nutrients: [raw(Nutrient.sugars, 9, 'g', per: Basis.perServing)],
        ),
      );
      expect(f.has(Nutrient.sugars), isFalse);
      expect(codes(f.issues), contains('serving_size_missing'));
    });

    test('ml serving for a solid is flagged', () {
      final f = normalize(
        NutritionInput(
          basis: Basis.per100g,
          servingSize: 200,
          servingUnit: 'ml',
          nutrients: [raw(Nutrient.sugars, 10, 'g', per: Basis.perServing)],
        ),
      );
      expect(f[Nutrient.sugars], 5);
      expect(codes(f.issues), contains('ml_assumed_as_g'));
    });
  });

  group('validate', () {
    test('a consistent label has no issues', () {
      expect(validate(facts(biscuit)), isEmpty);
    });

    test('errors invalidate the right nutrient', () {
      final issues = validate(
        facts(const {
          Nutrient.carbohydrates: 10,
          Nutrient.sugars: 12,
          Nutrient.fat: 2,
          Nutrient.saturatedFat: 3,
          Nutrient.protein: -1,
        }),
      );
      expect(
        codes(issues),
        containsAll(<String>[
          'sugars_exceed_carbs',
          'saturated_exceed_fat',
          'negative_value',
        ]),
      );
      expect(
        invalidNutrients(issues),
        containsAll(<Nutrient>[
          Nutrient.sugars,
          Nutrient.saturatedFat,
          Nutrient.protein,
        ]),
      );
    });

    test('rounding margin of 0.5 g is allowed', () {
      final issues = validate(
        facts(const {Nutrient.carbohydrates: 10, Nutrient.sugars: 10.4}),
      );
      expect(issues, isEmpty);
    });

    test('impossible energy and over-100 g values', () {
      final issues = validate(
        facts(const {Nutrient.energyKj: 4000, Nutrient.fat: 120}),
      );
      expect(
        codes(issues),
        containsAll(<String>['energy_impossible', 'over_100g']),
      );
    });

    test('macros over 100 g', () {
      final issues = validate(
        facts(const {
          Nutrient.fat: 40,
          Nutrient.carbohydrates: 60,
          Nutrient.protein: 10,
        }),
      );
      expect(codes(issues), contains('macros_exceed_100'));
    });

    test('energy mismatch is a warning, not an error', () {
      final issues = validate(
        facts(const {
          Nutrient.energyKcal: 200,
          Nutrient.protein: 10,
          Nutrient.carbohydrates: 60,
          Nutrient.fat: 20,
        }),
      );
      final mismatch = issues.firstWhere((i) => i.code == 'energy_mismatch');
      expect(mismatch.isError, isFalse);
      expect(invalidNutrients(issues), isEmpty);
    });

    test('energy within tolerance passes', () {
      // 4×10 + 4×60 + 9×20 = 460; declared 420 is within 15 %.
      final issues = validate(
        facts(const {
          Nutrient.energyKcal: 420,
          Nutrient.protein: 10,
          Nutrient.carbohydrates: 60,
          Nutrient.fat: 20,
        }),
      );
      expect(codes(issues), isNot(contains('energy_mismatch')));
    });

    test('declared salt and sodium that disagree', () {
      final issues = validate(
        facts(const {Nutrient.salt: 1.0, Nutrient.sodium: 200}),
      );
      expect(codes(issues), contains('salt_sodium_mismatch'));
    });
  });
}
