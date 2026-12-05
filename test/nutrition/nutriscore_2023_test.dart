import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/nutrition/category.dart';
import 'package:food_scanner/nutrition/nutriscore_2023.dart';

NutriScoreComponent _c(NutriScoreResult r, ComponentId id) => r.component(id)!;

void main() {
  group('thresholds are strictly greater-than', () {
    test('salt exactly on a threshold earns no extra point', () {
      final at = computeNutriScore2023(
        const NutriScoreInput(salt: 0.2),
        ScoringCategory.general,
      );
      final above = computeNutriScore2023(
        const NutriScoreInput(salt: 0.21),
        ScoringCategory.general,
      );
      expect(_c(at, ComponentId.salt).points, 0);
      expect(_c(above, ComponentId.salt).points, 1);
    });

    test('saturated fat ratio uses >=', () {
      final r = computeNutriScore2023(
        const NutriScoreInput(saturatedFat: 1, fat: 10),
        ScoringCategory.fatsOilsNutsSeeds,
      );
      expect(_c(r, ComponentId.saturatedFatRatio).value, 10);
      expect(_c(r, ComponentId.saturatedFatRatio).points, 1);
    });
  });

  group('protein', () {
    const highNegatives = NutriScoreInput(
      energyKj: 2100, // 6
      sugars: 25, // 7
      protein: 20, // 7
    );

    test('not counted for general foods with 11+ negative points', () {
      final r = computeNutriScore2023(highNegatives, ScoringCategory.general);
      expect(r.negativePoints, 13);
      expect(r.proteinCounted, isFalse);
      expect(r.score, 13);
    });

    test('always counted for cheese', () {
      final r = computeNutriScore2023(highNegatives, ScoringCategory.cheese);
      expect(r.proteinCounted, isTrue);
      expect(r.score, 13 - 7);
    });

    test('capped at 2 points for red meat', () {
      final r = computeNutriScore2023(
        const NutriScoreInput(protein: 20),
        ScoringCategory.redMeat,
      );
      expect(_c(r, ComponentId.protein).points, 2);
    });

    test('fats count protein only below 7 negative points', () {
      final r = computeNutriScore2023(
        const NutriScoreInput(saturatedFat: 14, fat: 92, protein: 5),
        ScoringCategory.fatsOilsNutsSeeds,
      );
      // 14 g × 37 = 518 kJ → 4 points; ratio 15.2 % → 1 point.
      expect(r.negativePoints, 5);
      expect(r.proteinCounted, isTrue);
    });
  });

  group('beverages', () {
    test('non-nutritive sweeteners add 4 points', () {
      final r = computeNutriScore2023(
        const NutriScoreInput(nonNutritiveSweeteners: 2),
        ScoringCategory.beverage,
      );
      expect(_c(r, ComponentId.nonNutritiveSweeteners).points, 4);
    });

    test('a beverage with a score of 0 is B, never A', () {
      final r = computeNutriScore2023(
        const NutriScoreInput(),
        ScoringCategory.beverage,
      );
      expect(r.score, 0);
      expect(r.grade, Grade.b);
    });

    test('water is always A', () {
      final r = computeNutriScore2023(
        const NutriScoreInput(sugars: 20),
        ScoringCategory.water,
      );
      expect(r.grade, Grade.a);
    });
  });

  group('grade boundaries', () {
    test('general foods', () {
      expect(gradeFor(0, ScoringCategory.general), Grade.a);
      expect(gradeFor(1, ScoringCategory.general), Grade.b);
      expect(gradeFor(2, ScoringCategory.general), Grade.b);
      expect(gradeFor(3, ScoringCategory.general), Grade.c);
      expect(gradeFor(10, ScoringCategory.general), Grade.c);
      expect(gradeFor(11, ScoringCategory.general), Grade.d);
      expect(gradeFor(18, ScoringCategory.general), Grade.d);
      expect(gradeFor(19, ScoringCategory.general), Grade.e);
    });

    test('fats, oils, nuts and seeds', () {
      expect(gradeFor(-6, ScoringCategory.fatsOilsNutsSeeds), Grade.a);
      expect(gradeFor(-5, ScoringCategory.fatsOilsNutsSeeds), Grade.b);
      expect(gradeFor(2, ScoringCategory.fatsOilsNutsSeeds), Grade.b);
      expect(gradeFor(3, ScoringCategory.fatsOilsNutsSeeds), Grade.c);
    });

    test('beverages', () {
      expect(gradeFor(2, ScoringCategory.beverage), Grade.b);
      expect(gradeFor(3, ScoringCategory.beverage), Grade.c);
      expect(gradeFor(6, ScoringCategory.beverage), Grade.c);
      expect(gradeFor(7, ScoringCategory.beverage), Grade.d);
      expect(gradeFor(9, ScoringCategory.beverage), Grade.d);
      expect(gradeFor(10, ScoringCategory.beverage), Grade.e);
    });
  });

  group('nextThreshold', () {
    test('negative: the value to get down to', () {
      final r = computeNutriScore2023(
        const NutriScoreInput(salt: 1.25),
        ScoringCategory.general,
      );
      expect(_c(r, ComponentId.salt).points, 6);
      expect(_c(r, ComponentId.salt).nextThreshold, 1.2);
    });

    test('negative with 0 points has nothing to improve', () {
      final r = computeNutriScore2023(
        const NutriScoreInput(salt: 0.1),
        ScoringCategory.general,
      );
      expect(_c(r, ComponentId.salt).nextThreshold, isNull);
    });

    test('positive: the value to exceed', () {
      final r = computeNutriScore2023(
        const NutriScoreInput(fibre: 3.5),
        ScoringCategory.general,
      );
      expect(_c(r, ComponentId.fibre).points, 1);
      expect(_c(r, ComponentId.fibre).nextThreshold, 4.1);
    });
  });

  test('saturatedFatRatio follows Open Food Facts rules', () {
    expect(saturatedFatRatio(null, 10), 0);
    expect(saturatedFatRatio(0, 10), 0);
    expect(saturatedFatRatio(14, 92), 15.2);
    expect(saturatedFatRatio(5, 0), 100);
  });
}
