import '../nutrition/nutrient.dart';
import '../nutrition/nutrition_facts.dart';

/// One snapshot of a product's data from one source at one time.
/// Stored append-only (docs/DATABASE_SCHEMA.md). Pure Dart.
class Observation {
  const Observation({
    required this.source,
    required this.observedAt,
    required this.basis,
    required this.nutrients,
    this.barcode,
    this.productName,
    this.brand,
    this.categoriesTags = const [],
    this.servingSize,
    this.servingUnit,
    this.fvlPercent,
    this.nonNutritiveSweeteners,
    this.ingredientsText,
    this.imageUrl,
    this.packSize,
    this.packUnit,
    this.offAdditiveTags = const [],
    this.offAllergenTags = const [],
    this.offTraceTags = const [],
    this.claims = const [],
    this.rawJson,
  });

  final ValueSource source;
  final DateTime observedAt;
  final String? barcode;
  final String? productName;
  final String? brand;
  final List<String> categoriesTags;

  /// [Basis.per100g] or [Basis.per100ml].
  final Basis basis;
  final double? servingSize;
  final String? servingUnit;
  final double? fvlPercent;
  final int? nonNutritiveSweeteners;
  final String? ingredientsText;
  final String? imageUrl;

  /// Net quantity of the pack, e.g. 52 (g).
  final double? packSize;

  /// `g` or `ml`.
  final String? packUnit;

  /// Open Food Facts' own analysis, e.g. `en:e322`, `en:milk`.
  final List<String> offAdditiveTags;
  final List<String> offAllergenTags;
  final List<String> offTraceTags;

  /// Nutrition claims on the pack, as `Claim` ids (`lib/audit/claims.dart`),
  /// from Open Food Facts labels or a photo of the front.
  final List<String> claims;

  /// Values exactly as read from the source.
  final List<RawNutrient> nutrients;

  /// Original payload, kept for reprocessing.
  final String? rawJson;

  NutritionInput toNutritionInput() => NutritionInput(
    basis: basis,
    nutrients: nutrients,
    servingSize: servingSize,
    servingUnit: servingUnit,
    fvlPercent: fvlPercent,
    nonNutritiveSweeteners: nonNutritiveSweeteners,
  );

  /// Identical content gives an identical fingerprint, so re-scanning an
  /// unchanged product doesn't add a new observation.
  String get fingerprint {
    final values =
        nutrients
            .map((n) => '${n.nutrient.id}:${n.value}${n.unit}/${n.per.id}')
            .toList()
          ..sort();
    return [
      source.id,
      productName ?? '',
      brand ?? '',
      categoriesTags.join(','),
      basis.id,
      '${servingSize ?? ''}${servingUnit ?? ''}',
      '${fvlPercent ?? ''}',
      '${nonNutritiveSweeteners ?? ''}',
      ingredientsText ?? '',
      '${packSize ?? ''}${packUnit ?? ''}',
      offAdditiveTags.join(','),
      offAllergenTags.join(','),
      offTraceTags.join(','),
      claims.join(','),
      values.join(','),
    ].join('|');
  }
}
