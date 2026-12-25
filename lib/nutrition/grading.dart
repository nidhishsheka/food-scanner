// Turns NutritionFacts into what the user sees: a grade (or range), a
// breakdown, India flags and a confidence level.
// docs/SCORING_SPEC.md §3, §6, §8 and docs/DATA_VALIDATION.md §6.

import 'category.dart';
import 'india_flags.dart';
import 'nutrient.dart';
import 'nutriscore_2023.dart';
import 'nutrition_facts.dart';
import 'score100.dart';
import 'validation.dart';

const algorithmVersion = 'ns2023-app0.1';

enum GradeStatus { graded, range, insufficientData, notApplicable }

enum Confidence { high, medium, low }

/// Inputs the grade can't be computed without.
enum RequiredInput {
  energy('Energy'),
  sugars('Sugars'),
  saturatedFat('Saturated fat'),
  salt('Salt or sodium'),
  protein('Protein'),
  fat('Fat');

  const RequiredInput(this.label);

  final String label;
}

class GradeResult {
  const GradeResult({
    required this.status,
    required this.category,
    required this.confidence,
    required this.issues,
    required this.notes,
    required this.indiaFlags,
    this.grade,
    this.minGrade,
    this.maxGrade,
    this.score,
    this.minScore,
    this.maxScore,
    this.breakdown,
    this.missing = const [],
  });

  final GradeStatus status;

  /// Set when [status] is [GradeStatus.graded].
  final Grade? grade;

  /// Set for [GradeStatus.range] and [GradeStatus.insufficientData].
  final Grade? minGrade;
  final Grade? maxGrade;

  /// Nutri-Score points; only when every required input is known.
  final int? score;

  /// Best and worst possible points when inputs are missing.
  final int? minScore;
  final int? maxScore;
  final CategoryDecision category;

  /// Computed with the known values; missing ones count 0 points.
  final NutriScoreResult? breakdown;
  final List<RequiredInput> missing;
  final List<ValidationIssue> issues;

  /// Plain statements about assumptions, e.g. "Fibre not declared".
  final List<String> notes;
  final List<IndiaFlag> indiaFlags;
  final Confidence confidence;

  String get version => algorithmVersion;

  /// 0–100 (higher is better), when the points are known.
  int? get score100Value {
    if (status == GradeStatus.notApplicable) return null;
    if (category.category == ScoringCategory.water) return 100;
    final s = score;
    return s == null ? null : score100(s, category.category);
  }

  /// Possible 0–100 scores when values are missing: (lowest, highest).
  (int, int)? get score100Range {
    if (score100Value != null || minScore == null || maxScore == null) {
      return null;
    }
    if (status == GradeStatus.insufficientData) return null;
    final lo = score100(maxScore!, category.category);
    final hi = score100(minScore!, category.category);
    if (lo == null || hi == null) return null;
    return (lo, hi);
  }

  /// "62", "38–55" or null.
  String? get score100Label {
    final v = score100Value;
    if (v != null) return '$v';
    final r = score100Range;
    if (r == null) return null;
    return r.$1 == r.$2 ? '${r.$1}' : '${r.$1}–${r.$2}';
  }

  /// "B", "C–D", or null.
  String? get gradeLabel => switch (status) {
    GradeStatus.graded => grade?.letter,
    GradeStatus.range => '${minGrade!.letter}–${maxGrade!.letter}',
    _ => null,
  };
}

/// Grades a product. Pure and deterministic.
GradeResult gradeProduct(NutritionFacts facts, CategoryDecision category) {
  final issues = validate(facts);
  final invalid = invalidNutrients(issues);
  final cat = category.category;
  final liquid = cat.isBeverage || facts.isLiquid;
  final notes = <String>[];

  final flags = evaluateIndiaFlags(facts, liquid: liquid, invalid: invalid);

  if (cat == ScoringCategory.notApplicable) {
    return GradeResult(
      status: GradeStatus.notApplicable,
      category: category,
      confidence: _confidence(facts, issues, const [], category),
      issues: issues,
      notes: const [],
      indiaFlags: flags,
    );
  }

  double? usable(Nutrient n) => invalid.contains(n) ? null : facts[n];

  final fat = usable(Nutrient.fat);
  final carbs = usable(Nutrient.carbohydrates);
  var sugars = usable(Nutrient.sugars);
  var saturatedFat = usable(Nutrient.saturatedFat);

  if (sugars == null && carbs == 0) {
    sugars = 0;
    notes.add('Sugars not declared; counted as 0 because carbohydrate is 0.');
  }
  if (saturatedFat == null && fat == 0) {
    saturatedFat = 0;
    notes.add('Saturated fat not declared; counted as 0 because fat is 0.');
  }

  final fibre = usable(Nutrient.fibre);
  if (fibre == null && cat != ScoringCategory.water) {
    notes.add('Fibre not declared; counted as 0 points.');
  }
  if (facts.fvlPercent == null && cat != ScoringCategory.water) {
    notes.add('Fruit, vegetable and legume content unknown; counted as 0.');
  }
  if (cat == ScoringCategory.beverage && facts.nonNutritiveSweeteners == null) {
    notes.add('Sweeteners not checked; assumed none.');
  }
  if (category.source == CategorySource.assumed) {
    notes.add('No category known; scored as a general food.');
  }
  if (category.source == CategorySource.inferred) {
    notes.add(
      'Scored as ${category.category.label.toLowerCase()}, guessed from '
      '${category.matchedTag ?? 'the product'}. Change it if that\'s wrong.',
    );
  }

  final input = NutriScoreInput(
    energyKj: usable(Nutrient.energyKj),
    sugars: sugars,
    saturatedFat: saturatedFat,
    fat: fat,
    salt: usable(Nutrient.salt),
    fibre: fibre,
    protein: usable(Nutrient.protein),
    fvlPercent: facts.fvlPercent,
    nonNutritiveSweeteners: facts.nonNutritiveSweeteners,
  );

  final breakdown = computeNutriScore2023(input, cat);

  if (cat == ScoringCategory.water) {
    return GradeResult(
      status: GradeStatus.graded,
      grade: Grade.a,
      score: breakdown.score,
      category: category,
      breakdown: breakdown,
      confidence: _confidence(facts, issues, const [], category),
      issues: issues,
      notes: notes,
      indiaFlags: flags,
    );
  }

  final missing = <RequiredInput>[
    if (input.energyKj == null) RequiredInput.energy,
    if (input.sugars == null) RequiredInput.sugars,
    if (input.saturatedFat == null) RequiredInput.saturatedFat,
    if (input.salt == null) RequiredInput.salt,
    if (input.protein == null) RequiredInput.protein,
    if (cat == ScoringCategory.fatsOilsNutsSeeds &&
        input.fat == null &&
        (input.saturatedFat ?? 1) > 0)
      RequiredInput.fat,
  ];

  final confidence = _confidence(facts, issues, missing, category);

  if (missing.isEmpty) {
    return GradeResult(
      status: GradeStatus.graded,
      grade: breakdown.grade,
      score: breakdown.score,
      category: category,
      breakdown: breakdown,
      confidence: confidence,
      issues: issues,
      notes: notes,
      indiaFlags: flags,
    );
  }

  final (lo, hi, minPts, maxPts) = _gradeBounds(input, cat, missing);
  final span = hi.index - lo.index;
  return GradeResult(
    status: span == 0
        ? GradeStatus.graded
        : span == 1
        ? GradeStatus.range
        : GradeStatus.insufficientData,
    grade: span == 0 ? lo : null,
    minGrade: lo,
    maxGrade: hi,
    minScore: minPts,
    maxScore: maxPts,
    category: category,
    breakdown: breakdown,
    missing: missing,
    confidence: confidence,
    issues: issues,
    notes: notes,
    indiaFlags: flags,
  );
}

/// Scores every best/worst combination of the missing inputs.
(Grade, Grade, int, int) _gradeBounds(
  NutriScoreInput input,
  ScoringCategory cat,
  List<RequiredInput> missing,
) {
  Grade? lo;
  Grade? hi;
  int? minPts;
  int? maxPts;
  final combos = 1 << missing.length;
  for (var mask = 0; mask < combos; mask++) {
    var i = input;
    for (var bit = 0; bit < missing.length; bit++) {
      final worst = (mask >> bit) & 1 == 1;
      i = _withExtreme(i, missing[bit], worst: worst);
    }
    final r = computeNutriScore2023(i, cat);
    final g = r.grade;
    if (lo == null || g.index < lo.index) lo = g;
    if (hi == null || g.index > hi.index) hi = g;
    if (minPts == null || r.score < minPts) minPts = r.score;
    if (maxPts == null || r.score > maxPts) maxPts = r.score;
  }
  return (lo!, hi!, minPts!, maxPts!);
}

NutriScoreInput _withExtreme(
  NutriScoreInput i,
  RequiredInput r, {
  required bool worst,
}) => switch (r) {
  RequiredInput.energy => i.copyWith(energyKj: worst ? 10000 : 0),
  RequiredInput.sugars => i.copyWith(sugars: worst ? 100 : 0),
  RequiredInput.saturatedFat => i.copyWith(saturatedFat: worst ? 100 : 0),
  RequiredInput.salt => i.copyWith(salt: worst ? 100 : 0),
  RequiredInput.protein => i.copyWith(protein: worst ? 0 : 100),
  // A higher fat value lowers the saturated fat share.
  RequiredInput.fat => i.copyWith(fat: worst ? (i.saturatedFat ?? 100) : 100),
};

const _scoringNutrients = [
  Nutrient.energyKj,
  Nutrient.sugars,
  Nutrient.saturatedFat,
  Nutrient.salt,
  Nutrient.protein,
  Nutrient.fat,
];

Confidence _confidence(
  NutritionFacts facts,
  List<ValidationIssue> issues,
  List<RequiredInput> missing,
  CategoryDecision category,
) {
  final unverified = _scoringNutrients.any(
    (n) => facts.values[n]?.isUnverifiedExtraction ?? false,
  );
  if (missing.isNotEmpty || issues.any((i) => i.isError) || unverified) {
    return Confidence.low;
  }
  final water = category.category == ScoringCategory.water;
  if (issues.isNotEmpty ||
      (!water && !facts.has(Nutrient.fibre)) ||
      category.source == CategorySource.assumed ||
      category.source == CategorySource.inferred) {
    return Confidence.medium;
  }
  return Confidence.high;
}
