// A 0–100 score for people who think in numbers. It is the Nutri-Score
// points, mapped onto 0–100 so that each grade keeps its own band:
//
//   A 80–100 · B 60–79 · C 40–59 · D 20–39 · E 0–19
//
// Within a band the mapping is linear in points, so the number and the
// letter always agree and the number is traceable to the points.
// docs/SCORING_SPEC.md §9.

import 'category.dart';

const score100Version = 'score100-0.1';

/// Lowest and highest Nutri-Score 2023 points possible per category:
/// minus all positive points, plus all negative points (SCORING_SPEC §5).
({int min, int max}) pointsRange(ScoringCategory c) => switch (c) {
  // Energy 10, sugars 10, saturated fat 10, salt 20, sweeteners 4;
  // protein 7, fibre 5, fruit/veg/legumes 6.
  ScoringCategory.beverage || ScoringCategory.water => (min: -18, max: 54),
  // Protein counts at most 2 points for red meat.
  ScoringCategory.redMeat => (min: -12, max: 55),
  // General, cheese, fats/oils/nuts/seeds: negatives 10+15+10+20,
  // positives 7+5+5.
  _ => (min: -17, max: 55),
};

/// Points bands per grade, best first: (A), B, C, D, E as [from, to].
List<(int, int)> _bands(ScoringCategory c) {
  final r = pointsRange(c);
  if (c == ScoringCategory.beverage) {
    // Only water gets A; the best a drink can get is B.
    return [(r.min, 2), (3, 6), (7, 9), (10, r.max)];
  }
  final aLimit = c == ScoringCategory.fatsOilsNutsSeeds ? -6 : 0;
  return [(r.min, aLimit), (aLimit + 1, 2), (3, 10), (11, 18), (19, r.max)];
}

/// Display bands, best first, matching [_bands].
List<(int, int)> _scoreBands(ScoringCategory c) => [
  if (c != ScoringCategory.beverage) (100, 80),
  (79, 60),
  (59, 40),
  (39, 20),
  (19, 0),
];

/// The 0–100 score for [points] in [category]. Higher is better.
/// Null for products Nutri-Score doesn't cover.
int? score100(int points, ScoringCategory category) {
  if (category == ScoringCategory.notApplicable) return null;
  if (category == ScoringCategory.water) return 100;
  final bands = _bands(category);
  final scores = _scoreBands(category);
  final range = pointsRange(category);
  final p = points.clamp(range.min, range.max);
  for (var i = 0; i < bands.length; i++) {
    final (from, to) = bands[i];
    if (p > to) continue;
    final (top, bottom) = scores[i];
    if (to == from) return top;
    final t = (p - from) / (to - from);
    return (top - t * (top - bottom)).round();
  }
  return 0;
}
