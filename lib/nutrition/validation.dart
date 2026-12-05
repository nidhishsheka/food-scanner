import 'nutrient.dart';
import 'nutrition_facts.dart';

enum IssueSeverity { error, warning }

/// A problem found in nutrition data. See docs/DATA_VALIDATION.md §4.
class ValidationIssue {
  const ValidationIssue({
    required this.code,
    required this.severity,
    required this.message,
    this.invalidates = const [],
  });

  final String code;
  final IssueSeverity severity;
  final String message;

  /// Nutrients that can't be used because of this issue (errors only).
  final List<Nutrient> invalidates;

  bool get isError => severity == IssueSeverity.error;

  @override
  String toString() => '${severity.name}:$code';
}

const double _margin = 0.5;
const double _maxEnergyKj = 3800;

/// Runs every check in docs/DATA_VALIDATION.md §4 and returns the issues,
/// including those found while normalising.
List<ValidationIssue> validate(NutritionFacts facts) {
  final issues = <ValidationIssue>[...facts.issues];

  for (final entry in facts.values.entries) {
    final n = entry.key;
    final v = entry.value.value;
    if (v < 0) {
      issues.add(
        ValidationIssue(
          code: 'negative_value',
          severity: IssueSeverity.error,
          message: '${n.label} is negative.',
          invalidates: [n],
        ),
      );
    } else if (n.unit == 'g' && v > 100) {
      issues.add(
        ValidationIssue(
          code: 'over_100g',
          severity: IssueSeverity.error,
          message: '${n.label} is more than 100 g per 100 g.',
          invalidates: [n],
        ),
      );
    }
  }

  final kj = facts[Nutrient.energyKj];
  if (kj != null && kj > _maxEnergyKj) {
    issues.add(
      const ValidationIssue(
        code: 'energy_impossible',
        severity: IssueSeverity.error,
        message: 'Energy is higher than pure fat (about 3700 kJ per 100 g).',
        invalidates: [Nutrient.energyKj, Nutrient.energyKcal],
      ),
    );
  }

  void exceeds(
    Nutrient part,
    Nutrient whole,
    String code,
    String message, {
    IssueSeverity severity = IssueSeverity.error,
  }) {
    final p = facts[part];
    final w = facts[whole];
    if (p != null && w != null && p > w + _margin) {
      issues.add(
        ValidationIssue(
          code: code,
          severity: severity,
          message: message,
          invalidates: severity == IssueSeverity.error ? [part] : const [],
        ),
      );
    }
  }

  exceeds(
    Nutrient.sugars,
    Nutrient.carbohydrates,
    'sugars_exceed_carbs',
    'Sugars are higher than total carbohydrate.',
  );
  exceeds(
    Nutrient.addedSugars,
    Nutrient.sugars,
    'added_exceed_total_sugars',
    'Added sugars are higher than total sugars.',
  );
  exceeds(
    Nutrient.saturatedFat,
    Nutrient.fat,
    'saturated_exceed_fat',
    'Saturated fat is higher than total fat.',
  );

  final fat = facts[Nutrient.fat];
  final carbs = facts[Nutrient.carbohydrates];
  final protein = facts[Nutrient.protein];
  final sat = facts[Nutrient.saturatedFat];
  final trans = facts[Nutrient.transFat];

  if (fat != null && carbs != null && protein != null) {
    if (fat + carbs + protein > 105) {
      issues.add(
        const ValidationIssue(
          code: 'macros_exceed_100',
          severity: IssueSeverity.error,
          message: 'Fat, carbohydrate and protein add up to more than 100 g.',
          invalidates: [Nutrient.fat, Nutrient.carbohydrates, Nutrient.protein],
        ),
      );
    }

    final kcal = facts[Nutrient.energyKcal];
    if (kcal != null) {
      final calculated = 4 * protein + 4 * carbs + 9 * fat;
      final diff = (kcal - calculated).abs();
      final tolerance = [kcal * 0.15, 20.0].reduce((a, b) => a > b ? a : b);
      if (diff > tolerance) {
        issues.add(
          ValidationIssue(
            code: 'energy_mismatch',
            severity: IssueSeverity.warning,
            message:
                'Declared energy (${kcal.round()} kcal) differs from the '
                'energy calculated from protein, carbohydrate and fat '
                '(${calculated.round()} kcal).',
          ),
        );
      }
    }
  }

  if (sat != null &&
      trans != null &&
      fat != null &&
      sat + trans > fat + _margin) {
    issues.add(
      const ValidationIssue(
        code: 'trans_plus_saturated_exceed_fat',
        severity: IssueSeverity.warning,
        message: 'Saturated plus trans fat is higher than total fat.',
      ),
    );
  }

  final salt = facts.values[Nutrient.salt];
  final sodium = facts.values[Nutrient.sodium];
  if (salt != null &&
      sodium != null &&
      salt.derivedFrom == null &&
      sodium.derivedFrom == null) {
    final saltFromSodium = sodium.value / 400;
    final bigger = salt.value > saltFromSodium ? salt.value : saltFromSodium;
    if (bigger > 0 && (salt.value - saltFromSodium).abs() / bigger > 0.10) {
      issues.add(
        const ValidationIssue(
          code: 'salt_sodium_mismatch',
          severity: IssueSeverity.warning,
          message:
              'Declared salt and sodium don\'t match (salt = sodium × 2.5).',
        ),
      );
    }
  }

  return issues;
}

/// Nutrients made unusable by error-level issues.
Set<Nutrient> invalidNutrients(List<ValidationIssue> issues) => {
  for (final i in issues)
    if (i.isError) ...i.invalidates,
};
