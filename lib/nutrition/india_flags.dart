// India reference flags, docs/SCORING_SPEC.md §7.
//
// Provisional: ICMR-NIN Dietary Guidelines for Indians 2024 "nutrients of
// concern" thresholds, as referenced in FSSAI's front-of-pack proposal.
// Replace when FSSAI notifies final thresholds, and bump [indiaFlagsVersion].

import 'nutrient.dart';
import 'nutrition_facts.dart';

const indiaFlagsVersion = 'icmr-nin-2024-ref';

const indiaFlagsSourceLabel = 'ICMR-NIN 2024 reference level';

enum IndiaFlagId {
  highEnergy('High energy', 'Energy', 'kcal'),
  highSalt('High salt', 'Salt', 'g'),
  highAddedSugar('High added sugar', 'Added sugar', 'g');

  const IndiaFlagId(this.label, this.nutrientLabel, this.unit);

  /// Shown when the threshold is exceeded.
  final String label;
  final String nutrientLabel;
  final String unit;
}

class IndiaFlag {
  const IndiaFlag({
    required this.id,
    required this.threshold,
    required this.value,
    required this.liquid,
  });

  final IndiaFlagId id;
  final double threshold;

  /// Null when the label doesn't declare the nutrient.
  final double? value;
  final bool liquid;

  bool get declared => value != null;
  bool get exceeded => value != null && value! > threshold;

  String get per => liquid ? 'per 100 ml' : 'per 100 g';
}

/// Evaluates all India flags. [liquid] uses the per-100 ml thresholds.
List<IndiaFlag> evaluateIndiaFlags(
  NutritionFacts facts, {
  required bool liquid,
  Set<Nutrient> invalid = const {},
}) {
  double? usable(Nutrient n) => invalid.contains(n) ? null : facts[n];

  return [
    IndiaFlag(
      id: IndiaFlagId.highEnergy,
      threshold: liquid ? 70 : 250,
      value: usable(Nutrient.energyKcal),
      liquid: liquid,
    ),
    IndiaFlag(
      id: IndiaFlagId.highSalt,
      threshold: liquid ? 0.175 : 0.625,
      value: usable(Nutrient.salt),
      liquid: liquid,
    ),
    IndiaFlag(
      id: IndiaFlagId.highAddedSugar,
      threshold: liquid ? 2 : 3,
      value: usable(Nutrient.addedSugars),
      liquid: liquid,
    ),
  ];
}
