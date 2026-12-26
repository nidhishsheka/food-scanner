// Label check: does the label agree with itself, and do the claims on the
// pack meet the FSSAI conditions? Pure Dart. docs/LABEL_AUDIT_SPEC.md.
//
// It flags things to check. A flag can come from label rounding, a
// printing error or a reading mistake; it is never an accusation.

import '../ingredients/analysis.dart';
import '../nutrition/explain.dart' show formatNumber;
import '../nutrition/nutrient.dart';
import '../nutrition/nutrition_facts.dart';
import '../nutrition/validation.dart';
import 'claims.dart';

const auditVersion = 'audit-1.0';

enum AuditKind {
  /// The label's numbers don't agree with each other.
  inconsistent,

  /// A claim on the pack doesn't meet its FSSAI condition.
  claimNotMet,

  /// A claim that the label's numbers support.
  claimMet,

  /// A claim that can't be checked: the value isn't on the label.
  cantCheck,
}

class AuditItem {
  const AuditItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.detail,
    required this.reference,
  });

  final String id;
  final AuditKind kind;
  final String title;
  final String detail;
  final String reference;

  bool get isFlag =>
      kind == AuditKind.inconsistent || kind == AuditKind.claimNotMet;

  @override
  String toString() => '${kind.name}:$id';
}

class AuditReport {
  const AuditReport({required this.items, required this.checks});

  final List<AuditItem> items;

  /// How many checks ran (consistency checks with enough data, plus claims).
  final int checks;

  List<AuditItem> get flags => [
    for (final i in items)
      if (i.isFlag) i,
  ];

  bool get clean => flags.isEmpty;
}

abstract final class AuditReference {
  static const claims =
      'FSSAI Advertising and Claims Regulations 2018, Schedule I';
  static const nonAddition =
      'FSSAI Advertising and Claims Regulations 2018, regulation 6 '
      '(non-addition claims)';
  static const label = 'The label itself (docs/DATA_VALIDATION.md)';
}

/// Plain-language titles for the validation checks that compare label
/// values with each other.
const _consistency = <String, String>{
  'energy_mismatch': 'Energy doesn\'t add up',
  'salt_sodium_mismatch': 'Salt and sodium don\'t match',
  'sugars_exceed_carbs': 'More sugar than carbohydrate',
  'added_exceed_total_sugars': 'More added sugar than total sugar',
  'saturated_exceed_fat': 'More saturated fat than total fat',
  'trans_plus_saturated_exceed_fat': 'Saturated plus trans fat exceeds fat',
  'macros_exceed_100': 'Nutrients add up to more than 100 g',
  'over_100g': 'A value is over 100 g per 100 g',
  'energy_impossible': 'Energy is impossibly high',
  'negative_value': 'A negative value',
};

/// Consistency checks that ran, given the values present.
int _consistencyChecksRun(NutritionFacts f) {
  bool has(List<Nutrient> ns) => ns.every(f.has);
  return [
    has([
      Nutrient.energyKcal,
      Nutrient.protein,
      Nutrient.carbohydrates,
      Nutrient.fat,
    ]),
    has([Nutrient.sugars, Nutrient.carbohydrates]),
    has([Nutrient.saturatedFat, Nutrient.fat]),
    has([Nutrient.addedSugars, Nutrient.sugars]),
    has([Nutrient.protein, Nutrient.carbohydrates, Nutrient.fat]),
  ].where((x) => x).length;
}

/// A claim's condition: per 100 g (solids) and per 100 ml (liquids).
/// `max` claims must not exceed the limit; `min` claims must reach it.
/// Where FSSAI allows a per-100-kcal alternative for minimums, it's used
/// too: the claim only fails if it fails every option.
class _Condition {
  const _Condition(
    this.nutrient, {
    this.solid,
    this.liquid,
    this.per100kcal,
    this.isMax = true,
    this.unit = 'g',
  });

  final Nutrient nutrient;
  final double? solid;
  final double? liquid;
  final double? per100kcal;
  final bool isMax;
  final String unit;
}

const _conditions = <Claim, _Condition>{
  Claim.sugarFree: _Condition(Nutrient.sugars, solid: 0.5, liquid: 0.5),
  Claim.lowSugar: _Condition(Nutrient.sugars, solid: 5, liquid: 2.5),
  Claim.fatFree: _Condition(Nutrient.fat, solid: 0.5, liquid: 0.5),
  Claim.lowFat: _Condition(Nutrient.fat, solid: 3, liquid: 1.5),
  Claim.saturatedFatFree: _Condition(
    Nutrient.saturatedFat,
    solid: 0.1,
    liquid: 0.1,
  ),
  Claim.lowSaturatedFat: _Condition(
    Nutrient.saturatedFat,
    solid: 1.5,
    liquid: 0.75,
  ),
  // "Less than 0.2 g"; checked as ≥ 0.2 g failing (see _meets).
  Claim.transFatFree: _Condition(Nutrient.transFat, solid: 0.2, liquid: 0.2),
  Claim.sodiumFree: _Condition(
    Nutrient.sodium,
    solid: 5,
    liquid: 5,
    unit: 'mg',
  ),
  Claim.veryLowSodium: _Condition(
    Nutrient.sodium,
    solid: 40,
    liquid: 40,
    unit: 'mg',
  ),
  Claim.lowSodium: _Condition(
    Nutrient.sodium,
    solid: 120,
    liquid: 120,
    unit: 'mg',
  ),
  Claim.lowEnergy: _Condition(
    Nutrient.energyKcal,
    solid: 40,
    liquid: 20,
    unit: 'kcal',
  ),
  // 10 % / 20 % of the protein RDA per 100 g (5 % / 10 % per 100 ml or
  // per 100 kcal), taking the RDA as 50 g, as the insights do.
  Claim.sourceOfProtein: _Condition(
    Nutrient.protein,
    solid: 5,
    liquid: 2.5,
    per100kcal: 2.5,
    isMax: false,
  ),
  Claim.highProtein: _Condition(
    Nutrient.protein,
    solid: 10,
    liquid: 5,
    per100kcal: 5,
    isMax: false,
  ),
  Claim.sourceOfFibre: _Condition(
    Nutrient.fibre,
    solid: 3,
    liquid: 1.5,
    per100kcal: 1.5,
    isMax: false,
  ),
  Claim.highFibre: _Condition(
    Nutrient.fibre,
    solid: 6,
    liquid: 3,
    per100kcal: 3,
    isMax: false,
  ),
};

String _v(double v, String unit) =>
    unit == 'g' ? '${formatNumber(v)} g' : '${v.round()} $unit';

AuditItem _checkClaim(
  Claim claim,
  NutritionFacts f,
  IngredientAnalysis? ingredients, {
  bool oilOrFat = false,
}) {
  AuditItem context(String detail, {bool supported = false}) => AuditItem(
    id: claim.id,
    kind: supported ? AuditKind.claimMet : AuditKind.cantCheck,
    title: '${claim.label} · ${supported ? "listed" : "needs context"}',
    detail: detail,
    reference: 'Packaging and ingredient declarations only',
  );
  final term = switch (claim) {
    Claim.whole => r'whole[ -]?wheat',
    Claim.honey => r'\bhoney\b',
    Claim.almond => r'\balmonds?\b',
    _ => null,
  };
  if (term != null) {
    final match = ingredients?.ingredients
        .where(
          (i) =>
              RegExp(term, caseSensitive: false).hasMatch(i.name) &&
              !RegExp(r'flavou?r', caseSensitive: false).hasMatch(i.text),
        )
        .firstOrNull;
    if (match == null) {
      return context(
        'No clear top-level match. Check the full ingredient list.',
      );
    }
    return context(
      'Declared: ${match.text}. First ingredient: ${ingredients!.ingredients.first.text}. Presence alone says nothing about nutritional quality.',
      supported: true,
    );
  }
  switch (claim) {
    case Claim.refined:
      return context(
        'Refined and added sugars are different claims. Sweetening ingredients detected: ${ingredients == null || ingredients.sugarNames.isEmpty ? "none identified" : ingredients.sugarNames.join(", ")}. Processing cannot be verified.',
      );
    case Claim.comparative:
      return context(
        'Compare equal quantities with the named original product. A reduction does not establish low sugar.',
      );
    case Claim.wellness:
      return context(
        'The ingredient list alone cannot establish this benefit. Check the nutrition panel and specific evidence.',
      );
    case Claim.evidence:
      return context(
        'Check the study, tested dose and population. These cannot be verified from the ingredient list.',
      );
    case Claim.cholesterol:
      return context(
        'Cholesterol data unavailable. Check saturated fat separately.',
      );
    default:
      break;
  }
  if (claim == Claim.noAddedSugar) {
    final sugars = ingredients?.sugarNames ?? const <String>[];
    final added = f[Nutrient.addedSugars];
    if (sugars.isNotEmpty &&
        sugars.every(
          (s) => ['maltodextrin', 'malt extract'].contains(s.toLowerCase()),
        ) &&
        (added ?? 0) == 0) {
      return context(
        'Check the purpose and composition of ${sugars.join(", ")} with the manufacturer.',
      );
    }
    if (sugars.isNotEmpty &&
        sugars.any(
          (s) => !['maltodextrin', 'malt extract'].contains(s.toLowerCase()),
        )) {
      return AuditItem(
        id: claim.id,
        kind: AuditKind.claimNotMet,
        title: '"${claim.label}", but the ingredients list sugar',
        detail: 'Ingredients include ${sugars.join(', ')}.',
        reference: AuditReference.nonAddition,
      );
    }
    if (added != null && added > 0) {
      return AuditItem(
        id: claim.id,
        kind: AuditKind.claimNotMet,
        title: '"${claim.label}", but added sugar is declared',
        detail: 'The label declares ${_v(added, 'g')} added sugar per 100.',
        reference: AuditReference.nonAddition,
      );
    }
    if (ingredients == null) {
      return AuditItem(
        id: claim.id,
        kind: AuditKind.cantCheck,
        title: '"${claim.label}": can\'t check',
        detail: 'Needs the ingredients list.',
        reference: AuditReference.nonAddition,
      );
    }
    return AuditItem(
      id: claim.id,
      kind: AuditKind.claimMet,
      title: '"${claim.label}": no obvious added sugar found',
      detail:
          'This ingredient screen cannot verify processing or every sugar substitute.',
      reference: AuditReference.nonAddition,
    );
  }

  final c = _conditions[claim]!;
  final liquid = f.isLiquid;
  final value = f[c.nutrient];
  if (f.values[c.nutrient]?.isUnverifiedExtraction == true ||
      invalidNutrients(validate(f)).contains(c.nutrient)) {
    return context('Check the nutrition value against the pack.');
  }
  if (!c.isMax &&
      value != null &&
      value < (liquid ? c.liquid! : c.solid!) &&
      c.per100kcal != null &&
      f[Nutrient.energyKcal] == null) {
    return context(
      'Energy is needed to check the alternative per-calorie threshold.',
    );
  }
  final basis = liquid ? '100 ml' : '100 g';
  if (value == null) {
    return AuditItem(
      id: claim.id,
      kind: AuditKind.cantCheck,
      title: '"${claim.label}": can\'t check',
      detail: '${c.nutrient.label} isn\'t on the label.',
      reference: AuditReference.claims,
    );
  }
  var limit = liquid ? c.liquid! : c.solid!;
  if (claim == Claim.transFatFree && oilOrFat) limit = 1;

  bool meets() {
    if (claim == Claim.transFatFree) return value < limit;
    if (c.isMax) return value <= limit;
    if (value >= limit) return true;
    final kcal = f[Nutrient.energyKcal];
    final alt = c.per100kcal;
    return alt != null && kcal != null && kcal > 0 && value * 100 / kcal >= alt;
  }

  final rule = claim == Claim.transFatFree
      ? 'less than ${_v(limit, c.unit)}'
      : c.isMax
      ? 'at most ${_v(limit, c.unit)}'
      : 'at least ${_v(limit, c.unit)}';
  final perKcal = !c.isMax && c.per100kcal != null
      ? ' (or ${_v(c.per100kcal!, c.unit)} per 100 kcal)'
      : '';
  final detail =
      '${c.nutrient.label}: ${_v(value, c.unit)} per $basis. '
      'FSSAI requires $rule per $basis$perKcal.';
  return meets()
      ? AuditItem(
          id: claim.id,
          kind: AuditKind.claimMet,
          title: '"${claim.label}" meets the FSSAI level',
          detail: detail,
          reference: AuditReference.claims,
        )
      : AuditItem(
          id: claim.id,
          kind: AuditKind.claimNotMet,
          title: '"${claim.label}" doesn\'t meet the FSSAI level',
          detail: detail,
          reference: AuditReference.claims,
        );
}

/// Checks the label. [issues] are the validation issues for these values
/// (`GradeResult.issues`); [claims] the claims on the pack.
AuditReport auditLabel({
  required NutritionFacts facts,
  List<ValidationIssue> issues = const [],
  List<Claim> claims = const [],
  IngredientAnalysis? ingredients,
  bool oilOrFat = false,
}) {
  final items = <AuditItem>[
    for (final i in issues)
      if (_consistency.containsKey(i.code))
        AuditItem(
          id: i.code,
          kind: AuditKind.inconsistent,
          title: _consistency[i.code]!,
          detail: i.message,
          reference: AuditReference.label,
        ),
    for (final c in claims)
      _checkClaim(c, facts, ingredients, oilOrFat: oilOrFat),
  ];
  items.sort((a, b) => a.kind.index.compareTo(b.kind.index));
  return AuditReport(
    items: items,
    checks: _consistencyChecksRun(facts) + claims.length,
  );
}
