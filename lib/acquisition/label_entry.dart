// A nutrition label as entered or confirmed by the user, and how it turns
// into an Observation. Pure Dart.
//
// The same model serves two flows:
// - manual entry: the user types every value;
// - verification (Milestone 3, part 2): a LabelExtraction pre-fills the
//   form and the user corrects it. The differences are kept as
//   FieldCorrections — the record of what the extractor got wrong.

import '../nutrition/nutrient.dart';
import '../nutrition/nutrition_facts.dart';
import 'observation.dart';

/// The rows of a nutrition label.
enum LabelField {
  energy('energy', 'Energy'),
  protein('protein', 'Protein'),
  carbohydrates('carbohydrates', 'Carbohydrate'),
  sugars('sugars', 'of which sugars'),
  addedSugars('added_sugars', 'of which added sugars'),
  fat('fat', 'Total fat'),
  saturatedFat('saturated_fat', 'of which saturated fat'),
  transFat('trans_fat', 'of which trans fat'),
  fibre('fibre', 'Dietary fibre'),
  saltOrSodium('salt_or_sodium', 'Sodium');

  const LabelField(this.id, this.label);

  final String id;
  final String label;

  /// Fields the grade can't be computed without.
  bool get requiredForGrade => switch (this) {
    energy || protein || sugars || saturatedFat || saltOrSodium => true,
    _ => false,
  };
}

enum EnergyUnit { kcal, kJ }

/// Indian labels usually give sodium in mg; some give salt in g.
enum SaltMode { sodiumMg, saltG }

/// A value read by an extractor, with how sure it was (0–1).
class ExtractedValue {
  const ExtractedValue(this.value, {this.confidence = 1});
  final double value;
  final double confidence;
}

/// What a label reader produced, before the user checks it.
class LabelExtraction {
  const LabelExtraction({
    required this.extractor,
    required this.values,
    this.per = Basis.per100g,
    this.servingSize,
    this.servingUnit = 'g',
    this.energyUnit = EnergyUnit.kcal,
    this.saltMode = SaltMode.sodiumMg,
    this.productName,
  });

  /// [ValueSource.ocrLocal] or [ValueSource.ocrVision].
  final ValueSource extractor;
  final Map<LabelField, ExtractedValue> values;
  final Basis per;
  final double? servingSize;
  final String servingUnit;
  final EnergyUnit energyUnit;
  final SaltMode saltMode;
  final String? productName;
}

/// The label as the user confirms it.
class LabelDraft {
  const LabelDraft({
    this.productName = '',
    this.brand = '',
    this.barcode,
    this.per = Basis.per100g,
    this.servingSize,
    this.servingUnit = 'g',
    this.energyUnit = EnergyUnit.kcal,
    this.saltMode = SaltMode.sodiumMg,
    this.values = const {},
    this.ingredientsText = '',
    this.packSize,
    this.claims = const [],
  });

  /// Pre-fills a draft from an extraction.
  factory LabelDraft.fromExtraction(LabelExtraction e, {String? barcode}) =>
      LabelDraft(
        productName: e.productName ?? '',
        barcode: barcode,
        per: e.per,
        servingSize: e.servingSize,
        servingUnit: e.servingUnit,
        energyUnit: e.energyUnit,
        saltMode: e.saltMode,
        values: {for (final v in e.values.entries) v.key: v.value.value},
      );

  final String productName;
  final String brand;
  final String? barcode;

  /// [Basis.per100g], [Basis.per100ml] or [Basis.perServing].
  final Basis per;
  final double? servingSize;

  /// `g` or `ml`.
  final String servingUnit;
  final EnergyUnit energyUnit;
  final SaltMode saltMode;
  final Map<LabelField, double> values;

  /// The ingredient list, as on the pack. Optional.
  final String ingredientsText;

  /// Net quantity of the pack, in [servingUnit]. Optional.
  final double? packSize;

  /// Claim ids found on the front of the pack (`lib/audit/claims.dart`).
  final List<String> claims;

  LabelDraft copyWith({
    String? productName,
    String? brand,
    Basis? per,
    double? Function()? servingSize,
    String? servingUnit,
    EnergyUnit? energyUnit,
    SaltMode? saltMode,
    Map<LabelField, double>? values,
    String? ingredientsText,
    double? Function()? packSize,
    List<String>? claims,
  }) => LabelDraft(
    productName: productName ?? this.productName,
    brand: brand ?? this.brand,
    barcode: barcode,
    per: per ?? this.per,
    servingSize: servingSize != null ? servingSize() : this.servingSize,
    servingUnit: servingUnit ?? this.servingUnit,
    energyUnit: energyUnit ?? this.energyUnit,
    saltMode: saltMode ?? this.saltMode,
    values: values ?? this.values,
    ingredientsText: ingredientsText ?? this.ingredientsText,
    packSize: packSize != null ? packSize() : this.packSize,
    claims: claims ?? this.claims,
  );

  /// Whether the product is a liquid, judged from the basis or serving unit.
  bool get isLiquid =>
      per == Basis.per100ml || (per == Basis.perServing && servingUnit == 'ml');

  /// Problems that must be fixed before saving.
  List<String> get blockingProblems => [
    if (productName.trim().isEmpty) 'Enter the product name.',
    if (values.isEmpty) 'Enter at least one value from the label.',
    if (per == Basis.perServing && (servingSize == null || servingSize! <= 0))
      'Enter the serving size, since the values are per serving.',
  ];

  bool get canSave => blockingProblems.isEmpty;
}

/// One difference between what an extractor read and what the user confirmed.
class FieldCorrection {
  const FieldCorrection({
    required this.field,
    required this.extracted,
    required this.corrected,
    this.confidence,
  });

  /// A [LabelField.id], or `serving_size` / `per`.
  final String field;

  /// Value with unit, e.g. "12.5 g". Null when the extractor didn't read
  /// this field.
  final String? extracted;

  /// Value with unit. Null when the user removed the value.
  final String? corrected;

  /// The extractor's confidence in its reading, when it had one.
  final double? confidence;

  @override
  String toString() => '$field: $extracted → $corrected';
}

/// The result of confirming a label.
class ConfirmedLabel {
  const ConfirmedLabel(this.observation, this.corrections);
  final Observation observation;
  final List<FieldCorrection> corrections;
}

(Nutrient, String) nutrientFor(LabelField f, LabelDraft d) => switch (f) {
  LabelField.energy =>
    d.energyUnit == EnergyUnit.kcal
        ? (Nutrient.energyKcal, 'kcal')
        : (Nutrient.energyKj, 'kJ'),
  LabelField.saltOrSodium =>
    d.saltMode == SaltMode.sodiumMg
        ? (Nutrient.sodium, 'mg')
        : (Nutrient.salt, 'g'),
  LabelField.protein => (Nutrient.protein, 'g'),
  LabelField.carbohydrates => (Nutrient.carbohydrates, 'g'),
  LabelField.sugars => (Nutrient.sugars, 'g'),
  LabelField.addedSugars => (Nutrient.addedSugars, 'g'),
  LabelField.fat => (Nutrient.fat, 'g'),
  LabelField.saturatedFat => (Nutrient.saturatedFat, 'g'),
  LabelField.transFat => (Nutrient.transFat, 'g'),
  LabelField.fibre => (Nutrient.fibre, 'g'),
};

/// The unit a field is read in, for an extraction.
String _extractionUnit(LabelField f, LabelExtraction e) => switch (f) {
  LabelField.energy => e.energyUnit == EnergyUnit.kcal ? 'kcal' : 'kJ',
  LabelField.saltOrSodium => e.saltMode == SaltMode.sodiumMg ? 'mg' : 'g',
  _ => 'g',
};

bool _same(double a, double b) => (a - b).abs() < 1e-9;

String _fmt(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

/// Turns a confirmed draft into an [Observation].
///
/// Value provenance (docs/DATA_VALIDATION.md §6):
/// - unchanged from the extraction → the extractor's source, verified;
/// - typed or changed by the user → [ValueSource.manual], verified.
ConfirmedLabel confirmLabel(
  LabelDraft d, {
  required DateTime now,
  LabelExtraction? extraction,
}) {
  final nutrients = <RawNutrient>[];
  for (final entry in d.values.entries) {
    final (nutrient, unit) = nutrientFor(entry.key, d);
    final ex = extraction?.values[entry.key];
    final unchanged =
        ex != null &&
        _same(ex.value, entry.value) &&
        _extractionUnit(entry.key, extraction!) == unit &&
        extraction.per == d.per;
    nutrients.add(
      RawNutrient(
        nutrient: nutrient,
        value: entry.value,
        unit: unit,
        per: d.per,
        source: unchanged ? extraction.extractor : ValueSource.manual,
        verified: true,
        confidence: unchanged ? ex.confidence : null,
      ),
    );
  }

  final observation = Observation(
    source: extraction?.extractor ?? ValueSource.manual,
    observedAt: now,
    barcode: d.barcode,
    productName: d.productName.trim(),
    brand: d.brand.trim().isEmpty ? null : d.brand.trim(),
    basis: d.isLiquid ? Basis.per100ml : Basis.per100g,
    servingSize: d.servingSize,
    servingUnit: d.servingSize == null ? null : d.servingUnit,
    ingredientsText: d.ingredientsText.trim().isEmpty
        ? null
        : d.ingredientsText.trim(),
    packSize: d.packSize,
    packUnit: d.packSize == null ? null : (d.isLiquid ? 'ml' : 'g'),
    claims: d.claims,
    nutrients: nutrients,
  );

  return ConfirmedLabel(
    observation,
    extraction == null ? const [] : _corrections(extraction, d),
  );
}

List<FieldCorrection> _corrections(LabelExtraction e, LabelDraft d) {
  final out = <FieldCorrection>[];

  if (e.per != d.per) {
    out.add(
      FieldCorrection(field: 'per', extracted: e.per.id, corrected: d.per.id),
    );
  }
  final es = e.servingSize;
  final ds = d.servingSize;
  if ((es == null) != (ds == null) || (es != null && !_same(es, ds!))) {
    out.add(
      FieldCorrection(
        field: 'serving_size',
        extracted: es == null ? null : '${_fmt(es)} ${e.servingUnit}',
        corrected: ds == null ? null : '${_fmt(ds)} ${d.servingUnit}',
      ),
    );
  }

  for (final f in LabelField.values) {
    final ex = e.values[f];
    final confirmed = d.values[f];
    if (ex == null && confirmed == null) continue;
    final exUnit = _extractionUnit(f, e);
    final (_, finalUnit) = nutrientFor(f, d);
    final same =
        ex != null &&
        confirmed != null &&
        _same(ex.value, confirmed) &&
        exUnit == finalUnit;
    if (same) continue;
    out.add(
      FieldCorrection(
        field: f.id,
        extracted: ex == null ? null : '${_fmt(ex.value)} $exUnit',
        corrected: confirmed == null ? null : '${_fmt(confirmed)} $finalUnit',
        confidence: ex?.confidence,
      ),
    );
  }
  return out;
}
