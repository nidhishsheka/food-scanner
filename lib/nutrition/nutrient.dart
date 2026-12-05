/// The nutrients the app understands.
///
/// [id] is the value stored in the database `nutrient_values.nutrient` column.
enum Nutrient {
  energyKj('energy_kj', 'Energy', 'kJ'),
  energyKcal('energy_kcal', 'Energy', 'kcal'),
  fat('fat', 'Fat', 'g'),
  saturatedFat('saturated_fat', 'Saturated fat', 'g'),
  transFat('trans_fat', 'Trans fat', 'g'),
  carbohydrates('carbohydrates', 'Carbohydrate', 'g'),
  sugars('sugars', 'Sugars', 'g'),
  addedSugars('added_sugars', 'Added sugars', 'g'),
  fibre('fibre', 'Fibre', 'g'),
  protein('protein', 'Protein', 'g'),
  salt('salt', 'Salt', 'g'),
  sodium('sodium', 'Sodium', 'mg');

  const Nutrient(this.id, this.label, this.unit);

  /// Stable identifier used in storage.
  final String id;

  /// Human-readable name.
  final String label;

  /// Canonical unit after normalisation.
  final String unit;

  /// Whether this nutrient is a mass measured in grams or milligrams.
  bool get isMass => unit == 'g' || unit == 'mg';

  static Nutrient? fromId(String id) {
    for (final n in Nutrient.values) {
      if (n.id == id) return n;
    }
    return null;
  }
}

/// What a nutrient value is "per".
enum Basis {
  per100g('100g', 'per 100 g'),
  per100ml('100ml', 'per 100 ml'),
  perServing('serving', 'per serving');

  const Basis(this.id, this.label);

  final String id;
  final String label;

  static Basis fromId(String id) =>
      Basis.values.firstWhere((b) => b.id == id, orElse: () => Basis.per100g);
}

/// Where a value came from.
enum ValueSource {
  off('off', 'Open Food Facts'),
  manual('manual', 'Entered by you'),
  ocrLocal('ocr_local', 'Read from label photo'),
  ocrVision('ocr_vision', 'Read from label photo (AI)');

  const ValueSource(this.id, this.label);

  final String id;
  final String label;

  /// Values read from a photo need the user's confirmation.
  bool get needsVerification => this == ocrLocal || this == ocrVision;

  static ValueSource fromId(String id) => ValueSource.values.firstWhere(
    (s) => s.id == id,
    orElse: () => ValueSource.manual,
  );
}
