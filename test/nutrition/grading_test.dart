import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/nutrition/category.dart';
import 'package:food_scanner/nutrition/grading.dart';
import 'package:food_scanner/nutrition/india_flags.dart';
import 'package:food_scanner/nutrition/nutriscore_2023.dart';
import 'package:food_scanner/nutrition/nutrient.dart';

import 'test_helpers.dart';

const general = CategoryDecision(
  ScoringCategory.general,
  CategorySource.offTags,
);

void main() {
  group('complete data', () {
    test('a typical biscuit is graded E with high confidence', () {
      final r = gradeProduct(facts(biscuit), general);
      // energy 2008 kJ → 5, sugars 25 → 7, sat fat 9 → 8, salt 0.875 → 4
      expect(r.status, GradeStatus.graded);
      expect(r.score, 24);
      expect(r.grade, Grade.e);
      expect(r.gradeLabel, 'E');
      expect(r.missing, isEmpty);
      expect(r.confidence, Confidence.high);
      expect(r.version, algorithmVersion);
    });

    test('fibre not declared lowers confidence to medium and is noted', () {
      final values = Map.of(biscuit)..remove(Nutrient.fibre);
      final r = gradeProduct(facts(values), general);
      expect(r.status, GradeStatus.graded);
      expect(r.confidence, Confidence.medium);
      expect(r.notes.any((n) => n.contains('Fibre not declared')), isTrue);
    });
  });

  group('missing required data', () {
    test('one missing input that cannot change the grade', () {
      // Already E from other nutrients; missing protein can only help, but
      // protein is not counted with this many negative points.
      final values = Map.of(biscuit)..remove(Nutrient.protein);
      values.remove(Nutrient.carbohydrates);
      final r = gradeProduct(facts(values), general);
      expect(r.status, GradeStatus.graded);
      expect(r.grade, Grade.e);
      expect(r.score, isNull);
      expect(r.missing, [RequiredInput.protein]);
      expect(r.confidence, Confidence.low);
    });

    test('salt missing gives a range or not-enough-data, never a grade', () {
      final r = gradeProduct(
        facts(const {
          Nutrient.energyKj: 400,
          Nutrient.sugars: 1,
          Nutrient.saturatedFat: 0.5,
          Nutrient.fat: 1,
          Nutrient.protein: 3,
        }),
        general,
      );
      expect(r.missing, [RequiredInput.salt]);
      expect(r.grade, isNull);
      expect(r.status, GradeStatus.insufficientData);
      expect(r.minGrade, Grade.a);
      expect(r.maxGrade, Grade.e);
    });

    test('two adjacent possible grades are shown as a range', () {
      // Without saturated fat: best case score 9 (C), worst case 19 (E)?
      // Use values where the spread is small: high everything else.
      final r = gradeProduct(
        facts(const {
          Nutrient.energyKj: 3400, // 10
          Nutrient.sugars: 52, // 15
          Nutrient.salt: 4.1, // 20
          Nutrient.protein: 1,
        }),
        general,
      );
      // Already 45 points without saturated fat → E whatever happens.
      expect(r.status, GradeStatus.graded);
      expect(r.grade, Grade.e);

      final r2 = gradeProduct(
        facts(const {
          Nutrient.energyKj: 1400, // 4
          Nutrient.sugars: 10.5, // 3
          Nutrient.salt: 0.3, // 1
          Nutrient.protein: 3, // 1, counted only if negatives < 11
        }),
        general,
      );
      // Saturated fat 0 → 8 − 1 = 7 (C); 10 points → 18 (D).
      expect(r2.status, GradeStatus.range);
      expect(r2.gradeLabel, 'C–D');
    });

    test('sugars count as 0 when carbohydrate is 0', () {
      final r = gradeProduct(
        facts(const {
          Nutrient.energyKj: 300,
          Nutrient.carbohydrates: 0,
          Nutrient.fat: 0,
          Nutrient.salt: 0,
          Nutrient.protein: 20,
        }),
        general,
      );
      expect(r.missing, isEmpty);
      expect(r.status, GradeStatus.graded);
      expect(r.notes.any((n) => n.startsWith('Sugars not declared')), isTrue);
      expect(
        r.notes.any((n) => n.startsWith('Saturated fat not declared')),
        isTrue,
      );
    });

    test('an invalid value is treated as missing', () {
      final values = Map.of(biscuit)..[Nutrient.sugars] = 90; // > carbs 70
      final r = gradeProduct(facts(values), general);
      expect(r.missing, [RequiredInput.sugars]);
      expect(r.issues.any((i) => i.code == 'sugars_exceed_carbs'), isTrue);
      expect(r.confidence, Confidence.low);
    });
  });

  group('categories', () {
    test('not applicable products get no grade', () {
      final r = gradeProduct(
        facts(biscuit),
        const CategoryDecision(
          ScoringCategory.notApplicable,
          CategorySource.offTags,
        ),
      );
      expect(r.status, GradeStatus.notApplicable);
      expect(r.grade, isNull);
      expect(r.gradeLabel, isNull);
    });

    test('water is A without any nutrition data', () {
      final r = gradeProduct(
        facts(const {}),
        const CategoryDecision(ScoringCategory.water, CategorySource.user),
      );
      expect(r.status, GradeStatus.graded);
      expect(r.grade, Grade.a);
    });

    test('an assumed category caps confidence at medium', () {
      final r = gradeProduct(
        facts(biscuit),
        const CategoryDecision(ScoringCategory.general, CategorySource.assumed),
      );
      expect(r.confidence, Confidence.medium);
    });
  });

  group('confidence', () {
    test('unverified label extraction is low confidence', () {
      final r = gradeProduct(
        facts(biscuit, source: ValueSource.ocrLocal, verified: false),
        general,
      );
      expect(r.status, GradeStatus.graded);
      expect(r.confidence, Confidence.low);
    });

    test('verified label extraction can be high confidence', () {
      final r = gradeProduct(
        facts(biscuit, source: ValueSource.ocrLocal, verified: true),
        general,
      );
      expect(r.confidence, Confidence.high);
    });
  });

  group('India flags', () {
    IndiaFlag flag(GradeResult r, IndiaFlagId id) =>
        r.indiaFlags.firstWhere((f) => f.id == id);

    test('solid thresholds', () {
      final r = gradeProduct(facts(biscuit), general);
      expect(flag(r, IndiaFlagId.highEnergy).exceeded, isTrue); // 480 > 250
      expect(flag(r, IndiaFlagId.highSalt).exceeded, isTrue); // 0.875 > 0.625
      expect(flag(r, IndiaFlagId.highAddedSugar).exceeded, isTrue); // 22 > 3
    });

    test('liquid thresholds for beverages', () {
      final r = gradeProduct(
        facts(const {
          Nutrient.energyKcal: 45,
          Nutrient.sugars: 11,
          Nutrient.addedSugars: 10,
          Nutrient.saturatedFat: 0,
          Nutrient.salt: 0.05,
          Nutrient.protein: 0,
        }, basis: Basis.per100ml),
        const CategoryDecision(ScoringCategory.beverage, CategorySource.user),
      );
      final sugar = flag(r, IndiaFlagId.highAddedSugar);
      expect(sugar.liquid, isTrue);
      expect(sugar.threshold, 2);
      expect(sugar.exceeded, isTrue);
      expect(flag(r, IndiaFlagId.highEnergy).exceeded, isFalse); // 45 < 70
    });

    test('undeclared added sugar is reported as not declared', () {
      final values = Map.of(biscuit)..remove(Nutrient.addedSugars);
      final r = gradeProduct(facts(values), general);
      final f = flag(r, IndiaFlagId.highAddedSugar);
      expect(f.declared, isFalse);
      expect(f.exceeded, isFalse);
    });
  });
}
