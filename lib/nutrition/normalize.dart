import 'nutrient.dart';
import 'nutrition_facts.dart';
import 'validation.dart';

/// Converts raw values (any unit, per 100 or per serving) into
/// [NutritionFacts]: per 100 g/ml, canonical units, with salt/sodium and
/// kJ/kcal filled in from each other. See docs/DATA_VALIDATION.md §1–3.
NutritionFacts normalize(NutritionInput input) {
  final issues = <ValidationIssue>[];
  final values = <Nutrient, NutrientValue>{};
  final servingSize = input.servingSize;
  final usableServing = servingSize != null && servingSize > 0;
  var mlAssumed = false;
  final missingServing = <Nutrient>{};

  // Per-100 values win over per-serving values for the same nutrient.
  final ordered = [...input.nutrients]
    ..sort((a, b) => _basisRank(a.per).compareTo(_basisRank(b.per)));

  for (final raw in ordered) {
    final target = _targetNutrient(raw);
    if (values.containsKey(target)) continue;

    var value = _toCanonicalUnit(raw, target);
    if (value == null) continue;

    if (raw.per == Basis.perServing) {
      if (!usableServing) {
        missingServing.add(target);
        continue;
      }
      value = value * 100 / servingSize;
      if (input.servingUnit == 'ml' && input.basis == Basis.per100g) {
        mlAssumed = true;
      }
    }

    values[target] = NutrientValue(
      value: _round4(value),
      source: raw.source,
      verified: raw.verified,
      confidence: raw.confidence,
      fromServing: raw.per == Basis.perServing,
    );
  }

  _derive(
    values,
    Nutrient.energyKj,
    Nutrient.energyKcal,
    (kcal) => kcal * 4.184,
  );
  _derive(values, Nutrient.energyKcal, Nutrient.energyKj, (kj) => kj / 4.184);
  _derive(values, Nutrient.salt, Nutrient.sodium, (mg) => mg / 400);
  _derive(values, Nutrient.sodium, Nutrient.salt, (g) => g * 400);

  if (missingServing.isNotEmpty) {
    issues.add(
      ValidationIssue(
        code: 'serving_size_missing',
        severity: IssueSeverity.warning,
        message:
            'Some values are given per serving, but the serving size is '
            'unknown: ${missingServing.map((n) => n.label).join(', ')}.',
      ),
    );
  }
  if (mlAssumed) {
    issues.add(
      const ValidationIssue(
        code: 'ml_assumed_as_g',
        severity: IssueSeverity.warning,
        message: 'Serving size in ml was treated as grams.',
      ),
    );
  }

  return NutritionFacts(
    basis: input.basis == Basis.per100ml ? Basis.per100ml : Basis.per100g,
    values: values,
    servingSize: usableServing ? servingSize : null,
    servingUnit: usableServing ? input.servingUnit : null,
    fvlPercent: input.fvlPercent,
    nonNutritiveSweeteners: input.nonNutritiveSweeteners,
    issues: issues,
  );
}

int _basisRank(Basis b) => b == Basis.perServing ? 1 : 0;

/// Energy given in the "other" unit is stored under the matching nutrient.
Nutrient _targetNutrient(RawNutrient raw) {
  if (raw.nutrient == Nutrient.energyKj && raw.unit == 'kcal') {
    return Nutrient.energyKcal;
  }
  if (raw.nutrient == Nutrient.energyKcal && raw.unit == 'kJ') {
    return Nutrient.energyKj;
  }
  return raw.nutrient;
}

double? _toCanonicalUnit(RawNutrient raw, Nutrient target) {
  final v = raw.value;
  switch (target) {
    case Nutrient.energyKj:
    case Nutrient.energyKcal:
      return v;
    default:
      final grams = switch (raw.unit) {
        'g' => v,
        'mg' => v / 1000,
        'µg' || 'ug' || 'mcg' => v / 1000000,
        _ => null,
      };
      if (grams == null) return null;
      return target.unit == 'mg' ? grams * 1000 : grams;
  }
}

void _derive(
  Map<Nutrient, NutrientValue> values,
  Nutrient target,
  Nutrient from,
  double Function(double) convert,
) {
  if (values.containsKey(target)) return;
  final source = values[from];
  if (source == null || source.derivedFrom != null) return;
  values[target] = NutrientValue(
    value: _round4(convert(source.value)),
    // Keeps the original source so provenance and verification carry over.
    source: source.source,
    verified: source.verified,
    confidence: source.confidence,
    derivedFrom: from,
    fromServing: source.fromServing,
  );
}

double _round4(double v) => (v * 10000).roundToDouble() / 10000;
