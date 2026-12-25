import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/nutrition/category.dart';
import 'package:food_scanner/nutrition/nutriscore_2023.dart';
import 'package:food_scanner/nutrition/score100.dart';

Grade gradeOf100(int s) => s >= 80
    ? Grade.a
    : s >= 60
    ? Grade.b
    : s >= 40
    ? Grade.c
    : s >= 20
    ? Grade.d
    : Grade.e;

void main() {
  test('general food: band edges', () {
    const g = ScoringCategory.general;
    expect(score100(-17, g), 100);
    expect(score100(0, g), 80);
    expect(score100(1, g), 79);
    expect(score100(2, g), 60);
    expect(score100(3, g), 59);
    expect(score100(10, g), 40);
    expect(score100(11, g), 39);
    expect(score100(18, g), 20);
    expect(score100(19, g), 19);
    expect(score100(24, g), 16);
    expect(score100(55, g), 0);
    expect(score100(99, g), 0); // clamped
  });

  test('drinks top out at 79 (B); water is 100', () {
    expect(score100(-18, ScoringCategory.beverage), 79);
    expect(score100(2, ScoringCategory.beverage), 60);
    expect(score100(10, ScoringCategory.beverage), 19);
    expect(score100(5, ScoringCategory.water), 100);
    expect(score100(0, ScoringCategory.notApplicable), isNull);
  });

  test('fats, oils, nuts: A ends at -6', () {
    expect(score100(-6, ScoringCategory.fatsOilsNutsSeeds), 80);
    expect(score100(-5, ScoringCategory.fatsOilsNutsSeeds), 79);
  });

  test('always agrees with the grade and never rises with more points', () {
    for (final c in [
      ScoringCategory.general,
      ScoringCategory.cheese,
      ScoringCategory.redMeat,
      ScoringCategory.fatsOilsNutsSeeds,
      ScoringCategory.beverage,
    ]) {
      final r = pointsRange(c);
      int? previous;
      for (var p = r.min; p <= r.max; p++) {
        final s = score100(p, c)!;
        expect(gradeOf100(s), gradeFor(p, c), reason: '$c $p → $s');
        if (previous != null) expect(s <= previous, isTrue);
        previous = s;
      }
    }
  });
}
