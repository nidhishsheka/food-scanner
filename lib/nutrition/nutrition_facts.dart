import 'nutrient.dart';
import 'validation.dart';

/// A value as read from a source, before normalisation.
class RawNutrient {
  const RawNutrient({
    required this.nutrient,
    required this.value,
    required this.unit,
    required this.per,
    required this.source,
    this.verified = false,
    this.confidence,
  });

  final Nutrient nutrient;
  final double value;

  /// `g`, `mg`, `µg`, `kJ` or `kcal`.
  final String unit;
  final Basis per;
  final ValueSource source;

  /// True when the user confirmed this value.
  final bool verified;

  /// 0–1, from label extraction. Null when not applicable.
  final double? confidence;
}

/// Everything needed to normalise one observation.
class NutritionInput {
  const NutritionInput({
    required this.basis,
    required this.nutrients,
    this.servingSize,
    this.servingUnit,
    this.fvlPercent,
    this.nonNutritiveSweeteners,
  });

  /// [Basis.per100g] or [Basis.per100ml]: what "per 100" means for this product.
  final Basis basis;
  final List<RawNutrient> nutrients;
  final double? servingSize;

  /// `g` or `ml`.
  final String? servingUnit;

  /// Estimated % of fruit, vegetables and legumes.
  final double? fvlPercent;

  /// Number of non-nutritive sweeteners in the ingredients.
  final int? nonNutritiveSweeteners;
}

/// A normalised value, per 100 g or 100 ml, in the nutrient's canonical unit.
class NutrientValue {
  const NutrientValue({
    required this.value,
    required this.source,
    this.verified = false,
    this.confidence,
    this.derivedFrom,
    this.fromServing = false,
  });

  final double value;
  final ValueSource source;
  final bool verified;
  final double? confidence;

  /// Set when this value was calculated from another nutrient.
  final Nutrient? derivedFrom;

  /// True when it was converted from a per-serving value.
  final bool fromServing;

  /// Unverified values read from a photo.
  bool get isUnverifiedExtraction => source.needsVerification && !verified;
}

/// Normalised nutrition data for one observation.
class NutritionFacts {
  const NutritionFacts({
    required this.basis,
    required this.values,
    this.servingSize,
    this.servingUnit,
    this.fvlPercent,
    this.nonNutritiveSweeteners,
    this.issues = const [],
  });

  /// [Basis.per100g] or [Basis.per100ml].
  final Basis basis;
  final Map<Nutrient, NutrientValue> values;
  final double? servingSize;
  final String? servingUnit;
  final double? fvlPercent;
  final int? nonNutritiveSweeteners;

  /// Issues found while normalising (e.g. serving size missing).
  final List<ValidationIssue> issues;

  double? operator [](Nutrient n) => values[n]?.value;

  bool has(Nutrient n) => values.containsKey(n);

  /// Value for one serving, when a serving size is known.
  double? perServing(Nutrient n) {
    final v = this[n];
    final size = servingSize;
    if (v == null || size == null || size <= 0) return null;
    return v * size / 100;
  }

  bool get isLiquid => basis == Basis.per100ml;
}
