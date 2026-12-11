// Side-by-side comparison and ranking of alternatives. Pure Dart.
// docs/COMPARISON_SPEC.md.

import '../nutrition/category.dart';
import '../nutrition/grading.dart';
import '../nutrition/nutrient.dart';
import '../nutrition/nutrition_facts.dart';
import '../nutrition/validation.dart';

enum Better { a, b, same, unknown }

/// Nutrients compared, and whether less is better.
const comparedNutrients = <(Nutrient, bool)>[
  (Nutrient.energyKcal, true),
  (Nutrient.sugars, true),
  (Nutrient.addedSugars, true),
  (Nutrient.saturatedFat, true),
  (Nutrient.transFat, true),
  (Nutrient.sodium, true),
  (Nutrient.fibre, false),
  (Nutrient.protein, false),
];

/// Differences smaller than this are "about the same".
double _tolerance(Nutrient n, double a, double b) {
  final absolute = switch (n) {
    Nutrient.energyKcal => 5.0,
    Nutrient.sodium => 10.0,
    _ => 0.2,
  };
  final relative = 0.05 * (a.abs() > b.abs() ? a.abs() : b.abs());
  return absolute > relative ? absolute : relative;
}

class ComparedNutrient {
  const ComparedNutrient(this.nutrient, this.a, this.b, this.better);

  final Nutrient nutrient;
  final double? a;
  final double? b;
  final Better better;
}

class Comparison {
  const Comparison({
    required this.gradeA,
    required this.gradeB,
    required this.overall,
    required this.rows,
    required this.warnings,
  });

  final GradeResult gradeA;
  final GradeResult gradeB;

  /// By grade, then Nutri-Score points. [Better.unknown] when either
  /// product has no single grade.
  final Better overall;
  final List<ComparedNutrient> rows;

  /// Reasons the comparison may be unfair.
  final List<String> warnings;

  List<Nutrient> betterIn(Better side) => [
    for (final r in rows)
      if (r.better == side) r.nutrient,
  ];
}

Better _overall(GradeResult a, GradeResult b) {
  final ga = a.status == GradeStatus.graded ? a.grade : null;
  final gb = b.status == GradeStatus.graded ? b.grade : null;
  if (ga == null || gb == null) return Better.unknown;
  if (ga.index != gb.index) return ga.index < gb.index ? Better.a : Better.b;
  final sa = a.score;
  final sb = b.score;
  if (sa == null || sb == null || sa == sb) return Better.same;
  return sa < sb ? Better.a : Better.b;
}

Comparison compareProducts({
  required NutritionFacts factsA,
  required GradeResult gradeA,
  required NutritionFacts factsB,
  required GradeResult gradeB,
}) {
  final invalidA = invalidNutrients(gradeA.issues);
  final invalidB = invalidNutrients(gradeB.issues);
  final rows = <ComparedNutrient>[];
  for (final (n, lowerIsBetter) in comparedNutrients) {
    final a = invalidA.contains(n) ? null : factsA[n];
    final b = invalidB.contains(n) ? null : factsB[n];
    if (a == null && b == null) continue;
    Better better;
    if (a == null || b == null) {
      better = Better.unknown;
    } else if ((a - b).abs() <= _tolerance(n, a, b)) {
      better = Better.same;
    } else {
      final aLess = a < b;
      better = aLess == lowerIsBetter ? Better.a : Better.b;
    }
    rows.add(ComparedNutrient(n, a, b, better));
  }

  final catA = gradeA.category.category;
  final catB = gradeB.category.category;
  return Comparison(
    gradeA: gradeA,
    gradeB: gradeB,
    overall: _overall(gradeA, gradeB),
    rows: rows,
    warnings: [
      if (catA != catB)
        'These are different kinds of product (${catA.label} and '
            '${catB.label}). Grades are most useful within one kind.',
      if (factsA.isLiquid != factsB.isLiquid)
        'One is measured per 100 g and the other per 100 ml.',
    ],
  );
}

/// A product that might be a better choice.
class Alternative<T> {
  const Alternative(this.item, this.grade);
  final T item;
  final GradeResult grade;
}

/// Keeps candidates with a better grade than [current] (or, when the
/// current product has no single grade, all graded ones), best first.
List<Alternative<T>> rankAlternatives<T>(
  GradeResult current,
  List<Alternative<T>> candidates, {
  int limit = 5,
}) {
  final cur = current.status == GradeStatus.graded ? current.grade : null;
  final curScore = current.score;
  bool better(GradeResult g) {
    if (g.status != GradeStatus.graded || g.grade == null) return false;
    if (cur == null) return true;
    if (g.grade!.index != cur.index) return g.grade!.index < cur.index;
    return curScore != null && g.score != null && g.score! < curScore;
  }

  final kept =
      [
        for (final c in candidates)
          if (better(c.grade) &&
              c.grade.category.category != ScoringCategory.notApplicable)
            c,
      ]..sort((x, y) {
        final byGrade = x.grade.grade!.index.compareTo(y.grade.grade!.index);
        if (byGrade != 0) return byGrade;
        return (x.grade.score ?? 99).compareTo(y.grade.score ?? 99);
      });
  return kept.take(limit).toList();
}

/// The most specific Open Food Facts category (tags go general → specific).
String? mostSpecificCategory(List<String> tags) =>
    tags.isEmpty ? null : tags.last;
