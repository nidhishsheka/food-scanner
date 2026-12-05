// Nutri-Score 2023, exactly as specified in docs/SCORING_SPEC.md §5.
//
// This file is the algorithm only: numbers in, points and grade out.
// Missing data, categories and explanations are handled in grading.dart.
// Parity with Open Food Facts is enforced by
// test/nutrition/nutriscore_2023_parity_test.dart.

import 'category.dart';

enum Grade {
  a,
  b,
  c,
  d,
  e;

  String get letter => name.toUpperCase();

  static Grade? fromLetter(String? s) {
    for (final g in Grade.values) {
      if (g.name == s?.toLowerCase()) return g;
    }
    return null;
  }
}

enum ComponentId {
  energy('energy', 'Energy', 'kJ'),
  energyFromSaturatedFat(
    'energy_from_saturated_fat',
    'Energy from saturated fat',
    'kJ',
  ),
  sugars('sugars', 'Sugars', 'g'),
  saturatedFat('saturated_fat', 'Saturated fat', 'g'),
  saturatedFatRatio('saturated_fat_ratio', 'Saturated fat share of fat', '%'),
  salt('salt', 'Salt', 'g'),
  nonNutritiveSweeteners(
    'non_nutritive_sweeteners',
    'Non-nutritive sweeteners',
    '',
  ),
  protein('proteins', 'Protein', 'g'),
  fibre('fiber', 'Fibre', 'g'),
  fruitsVegetablesLegumes(
    'fruits_vegetables_legumes',
    'Fruit, vegetables and legumes',
    '%',
  );

  const ComponentId(this.offId, this.label, this.unit);

  /// Identifier used by Open Food Facts.
  final String offId;
  final String label;
  final String unit;
}

/// Inputs per 100 g (or 100 ml for beverages). Null counts as 0 points.
class NutriScoreInput {
  const NutriScoreInput({
    this.energyKj,
    this.sugars,
    this.saturatedFat,
    this.fat,
    this.salt,
    this.fibre,
    this.protein,
    this.fvlPercent,
    this.nonNutritiveSweeteners,
  });

  final double? energyKj;
  final double? sugars;
  final double? saturatedFat;
  final double? fat;
  final double? salt;
  final double? fibre;
  final double? protein;
  final double? fvlPercent;
  final int? nonNutritiveSweeteners;

  NutriScoreInput copyWith({
    double? energyKj,
    double? sugars,
    double? saturatedFat,
    double? fat,
    double? salt,
    double? protein,
  }) => NutriScoreInput(
    energyKj: energyKj ?? this.energyKj,
    sugars: sugars ?? this.sugars,
    saturatedFat: saturatedFat ?? this.saturatedFat,
    fat: fat ?? this.fat,
    salt: salt ?? this.salt,
    fibre: fibre,
    protein: protein ?? this.protein,
    fvlPercent: fvlPercent,
    nonNutritiveSweeteners: nonNutritiveSweeteners,
  );
}

class NutriScoreComponent {
  const NutriScoreComponent({
    required this.id,
    required this.value,
    required this.points,
    required this.maxPoints,
    required this.negative,
    required this.counted,
    required this.thresholds,
    this.inclusive = false,
  });

  final ComponentId id;

  /// The value used, or null when it was not available.
  final double? value;
  final int points;
  final int maxPoints;

  /// True for components that add to the score (bad), false for those that
  /// subtract (good).
  final bool negative;

  /// False when the component is shown but not counted (protein, sometimes).
  final bool counted;
  final List<double> thresholds;

  /// True when points are earned at `>=` rather than `>`.
  final bool inclusive;

  /// For a negative component: the value it must be at or below (below, if
  /// [inclusive]) to lose one point. For a positive component: the value it
  /// must exceed (reach, if [inclusive]) to gain one point.
  /// Null when no change is possible.
  double? get nextThreshold {
    final v = value ?? 0;
    if (negative) {
      double? best;
      for (final t in thresholds) {
        if (inclusive ? v >= t : v > t) best = t;
      }
      return best;
    }
    for (final t in thresholds) {
      if (inclusive ? v < t : v <= t) return t;
    }
    return null;
  }
}

class NutriScoreResult {
  const NutriScoreResult({
    required this.score,
    required this.grade,
    required this.components,
    required this.negativePoints,
    required this.positivePoints,
    required this.proteinCounted,
    required this.proteinReason,
  });

  final int score;
  final Grade grade;
  final List<NutriScoreComponent> components;
  final int negativePoints;
  final int positivePoints;
  final bool proteinCounted;
  final String proteinReason;

  NutriScoreComponent? component(ComponentId id) {
    for (final c in components) {
      if (c.id == id) return c;
    }
    return null;
  }
}

const List<double> _energy = [
  335,
  670,
  1005,
  1340,
  1675,
  2010,
  2345,
  2680,
  3015,
  3350,
];
const List<double> _energyBeverages = [
  30,
  90,
  150,
  210,
  240,
  270,
  300,
  330,
  360,
  390,
];
const List<double> _energyFromSatFat = [
  120, 240, 360, 480, 600, 720, 840, 960, 1080, 1200, //
];
const List<double> _sugars = [
  3.4, 6.8, 10, 14, 17, 20, 24, 27, 31, 34, 37, 41, 44, 48, 51, //
];
const List<double> _sugarsBeverages = [0.5, 2, 3.5, 5, 6, 7, 8, 9, 10, 11];
const List<double> _saturatedFat = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];
const List<double> _saturatedFatRatio = [
  10,
  16,
  22,
  28,
  34,
  40,
  46,
  52,
  58,
  64,
];
const List<double> _salt = [
  0.2, 0.4, 0.6, 0.8, 1, 1.2, 1.4, 1.6, 1.8, 2, //
  2.2, 2.4, 2.6, 2.8, 3, 3.2, 3.4, 3.6, 3.8, 4,
];
const List<double> _fvl = [40, 60, 80, 80, 80];
const List<double> _fvlBeverages = [40, 40, 60, 60, 80, 80];
const List<double> _fibre = [3.0, 4.1, 5.2, 6.3, 7.4];
const List<double> _protein = [2.4, 4.8, 7.2, 9.6, 12, 14, 17];
const List<double> _proteinBeverages = [1.2, 1.5, 1.8, 2.1, 2.4, 2.7, 3.0];

int _points(double? value, List<double> thresholds, {bool inclusive = false}) {
  if (value == null) return 0;
  var p = 0;
  for (final t in thresholds) {
    if (inclusive ? value >= t : value > t) p++;
  }
  return p;
}

double _round1(double v) => (v * 10).roundToDouble() / 10;

/// Saturated fat as % of fat, per Open Food Facts' rules.
double saturatedFatRatio(double? saturatedFat, double? fat) {
  final sat = saturatedFat;
  if (sat == null || sat <= 0) return 0;
  var f = fat ?? 0;
  if (f <= 0) f = sat;
  return _round1(sat / f * 100);
}

/// Computes the Nutri-Score 2023 score and grade.
///
/// [category] must not be [ScoringCategory.notApplicable].
NutriScoreResult computeNutriScore2023(
  NutriScoreInput input,
  ScoringCategory category,
) {
  assert(category != ScoringCategory.notApplicable);
  final beverage = category.isBeverage;
  final fats = category == ScoringCategory.fatsOilsNutsSeeds;

  NutriScoreComponent make(
    ComponentId id,
    double? value,
    List<double> thresholds, {
    required bool negative,
    bool counted = true,
    bool inclusive = false,
    int? cap,
  }) {
    var p = _points(value, thresholds, inclusive: inclusive);
    if (cap != null && p > cap) p = cap;
    return NutriScoreComponent(
      id: id,
      value: value,
      points: p,
      maxPoints: thresholds.length,
      negative: negative,
      counted: counted,
      thresholds: thresholds,
      inclusive: inclusive,
    );
  }

  final negatives = <NutriScoreComponent>[
    if (fats)
      make(
        ComponentId.energyFromSaturatedFat,
        input.saturatedFat == null ? null : input.saturatedFat! * 37,
        _energyFromSatFat,
        negative: true,
      )
    else
      make(
        ComponentId.energy,
        input.energyKj,
        beverage ? _energyBeverages : _energy,
        negative: true,
      ),
    make(
      ComponentId.sugars,
      input.sugars,
      beverage ? _sugarsBeverages : _sugars,
      negative: true,
    ),
    if (fats)
      make(
        ComponentId.saturatedFatRatio,
        saturatedFatRatio(input.saturatedFat, input.fat),
        _saturatedFatRatio,
        negative: true,
        inclusive: true,
      )
    else
      make(
        ComponentId.saturatedFat,
        input.saturatedFat,
        _saturatedFat,
        negative: true,
      ),
    make(ComponentId.salt, input.salt, _salt, negative: true),
    if (beverage)
      NutriScoreComponent(
        id: ComponentId.nonNutritiveSweeteners,
        value: (input.nonNutritiveSweeteners ?? 0).toDouble(),
        points: (input.nonNutritiveSweeteners ?? 0) > 0 ? 4 : 0,
        maxPoints: 4,
        negative: true,
        counted: true,
        thresholds: const [0],
      ),
  ];

  final negativePoints = negatives.fold<int>(0, (sum, c) => sum + c.points);

  final bool proteinCounted;
  final String proteinReason;
  if (beverage) {
    proteinCounted = true;
    proteinReason = 'beverage';
  } else if (category == ScoringCategory.cheese) {
    proteinCounted = true;
    proteinReason = 'cheese';
  } else if (fats) {
    proteinCounted = negativePoints < 7;
    proteinReason = proteinCounted
        ? 'negative points are below 7'
        : 'negative points are 7 or more';
  } else {
    proteinCounted = negativePoints < 11;
    proteinReason = proteinCounted
        ? 'negative points are below 11'
        : 'negative points are 11 or more';
  }

  final positives = <NutriScoreComponent>[
    make(
      ComponentId.protein,
      input.protein,
      beverage ? _proteinBeverages : _protein,
      negative: false,
      counted: proteinCounted,
      cap: category == ScoringCategory.redMeat ? 2 : null,
    ),
    make(ComponentId.fibre, input.fibre, _fibre, negative: false),
    make(
      ComponentId.fruitsVegetablesLegumes,
      input.fvlPercent == null ? null : _round1(input.fvlPercent!),
      beverage ? _fvlBeverages : _fvl,
      negative: false,
    ),
  ];

  final positivePoints = positives
      .where((c) => c.counted)
      .fold<int>(0, (sum, c) => sum + c.points);

  final score = negativePoints - positivePoints;

  return NutriScoreResult(
    score: score,
    grade: gradeFor(score, category),
    components: [...negatives, ...positives],
    negativePoints: negativePoints,
    positivePoints: positivePoints,
    proteinCounted: proteinCounted,
    proteinReason: proteinReason,
  );
}

/// Grade boundaries, docs/SCORING_SPEC.md §5.4.
Grade gradeFor(int score, ScoringCategory category) {
  if (category == ScoringCategory.water) return Grade.a;
  if (category == ScoringCategory.beverage) {
    if (score <= 2) return Grade.b;
    if (score <= 6) return Grade.c;
    if (score <= 9) return Grade.d;
    return Grade.e;
  }
  final aLimit = category == ScoringCategory.fatsOilsNutsSeeds ? -6 : 0;
  if (score <= aLimit) return Grade.a;
  if (score <= 2) return Grade.b;
  if (score <= 10) return Grade.c;
  if (score <= 18) return Grade.d;
  return Grade.e;
}
