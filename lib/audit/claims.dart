// Nutrition claims printed on packs, and the FSSAI conditions for them.
// Pure Dart. docs/LABEL_AUDIT_SPEC.md §2.

/// FSSAI Advertising and Claims Regulations 2018, Schedule I, plus the
/// non-addition of sugars (regulation 6).
enum Claim {
  sugarFree('sugar_free', 'Sugar free'),
  lowSugar('low_sugar', 'Low sugar'),
  noAddedSugar('no_added_sugar', 'No added sugar'),
  fatFree('fat_free', 'Fat free'),
  lowFat('low_fat', 'Low fat'),
  saturatedFatFree('saturated_fat_free', 'Saturated fat free'),
  lowSaturatedFat('low_saturated_fat', 'Low saturated fat'),
  transFatFree('trans_fat_free', 'Trans fat free'),
  sodiumFree('sodium_free', 'Sodium / salt free'),
  veryLowSodium('very_low_sodium', 'Very low sodium'),
  lowSodium('low_sodium', 'Low sodium / salt'),
  lowEnergy('low_energy', 'Low calorie'),
  sourceOfProtein('source_of_protein', 'Source of protein'),
  highProtein('high_protein', 'High protein'),
  sourceOfFibre('source_of_fibre', 'Source of fibre'),
  highFibre('high_fibre', 'High fibre');

  const Claim(this.id, this.label);

  final String id;
  final String label;

  static Claim? fromId(String id) =>
      Claim.values.where((c) => c.id == id).firstOrNull;
}

/// Wordings that make each claim. Longer phrases are matched first, and
/// matched text is removed, so "trans fat free" isn't also "fat free".
const _phrases = <Claim, List<String>>{
  Claim.noAddedSugar: [
    'no added sugars',
    'no added sugar',
    'no sugar added',
    'without added sugar',
    'zero added sugar',
    'no refined sugar added',
  ],
  Claim.sugarFree: [
    'sugar free',
    'sugarfree',
    'zero sugar',
    '0 g sugar',
    '0g sugar',
    'no sugar',
  ],
  Claim.lowSugar: ['low sugar', 'low in sugar'],
  Claim.transFatFree: [
    'trans fat free',
    'zero trans fat',
    'no trans fat',
    '0 g trans fat',
    '0g trans fat',
    '0 trans fat',
  ],
  Claim.saturatedFatFree: ['saturated fat free', 'zero saturated fat'],
  Claim.lowSaturatedFat: ['low saturated fat', 'low in saturated fat'],
  Claim.fatFree: ['fat free', 'zero fat', '0 fat', '0 percent fat', 'no fat'],
  Claim.lowFat: ['low fat', 'low in fat'],
  Claim.sodiumFree: ['sodium free', 'salt free', 'zero sodium'],
  Claim.veryLowSodium: ['very low sodium', 'very low salt'],
  Claim.lowSodium: ['low sodium', 'low salt', 'low in sodium', 'low in salt'],
  Claim.lowEnergy: ['low calorie', 'low calories', 'low cal', 'low energy'],
  Claim.highProtein: [
    'high protein',
    'high proteins',
    'high in protein',
    'rich in protein',
    'protein rich',
    'rich source of protein',
    'excellent source of protein',
  ],
  Claim.sourceOfProtein: [
    'source of protein',
    'source of proteins',
    'good source of protein',
    'protein source',
  ],
  Claim.highFibre: [
    'high fibre',
    'high fibres',
    'high fiber',
    'high in fibre',
    'high in fiber',
    'rich in fibre',
    'rich in fiber',
    'fibre rich',
    'fiber rich',
  ],
  Claim.sourceOfFibre: [
    'source of fibre',
    'source of fibres',
    'source of fiber',
    'good source of fibre',
    'good source of fiber',
  ],
};

/// "en:no-added-sugar" → "no added sugar".
String claimTextFromTag(String tag) =>
    tag.replaceFirst(RegExp(r'^[a-z]{2}:'), '').replaceAll('-', ' ');

/// Claims found in [text] (front-of-pack OCR, Open Food Facts labels).
List<Claim> claimsFromText(String text) {
  var t =
      ' ${text.toLowerCase().replaceAll('%', ' percent ').replaceAll(RegExp(r'[^a-z0-9]+'), ' ')} ';
  final all = [
    for (final e in _phrases.entries)
      for (final p in e.value) (e.key, p),
  ]..sort((a, b) => b.$2.length.compareTo(a.$2.length));
  final found = <Claim>{};
  for (final (claim, phrase) in all) {
    final needle = ' $phrase ';
    if (t.contains(needle)) {
      found.add(claim);
      t = t.replaceAll(needle, ' | ');
    }
  }
  // "High" implies "source"; keep only the stronger one.
  if (found.contains(Claim.highProtein)) found.remove(Claim.sourceOfProtein);
  if (found.contains(Claim.highFibre)) found.remove(Claim.sourceOfFibre);
  return [
    for (final c in Claim.values)
      if (found.contains(c)) c,
  ];
}
