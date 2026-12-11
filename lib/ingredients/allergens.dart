// Allergen detection. Pure Dart.
//
// The first eight follow the FSSAI Labelling and Display Regulations 2020
// allergen list; sesame and mustard are added because they are common in
// Indian foods and declared in many other countries.
//
// Detection is by keywords, including Indian names, with explicit
// exceptions (cocoa butter is not milk; nutmeg is not a nut). It can miss
// things: the label's own "Contains" statement always counts too, and the
// app says that the pack is the authority.

enum Allergen {
  gluten('Gluten (wheat, barley, rye, oats)', 'en:gluten'),
  crustaceans('Crustaceans', 'en:crustaceans'),
  milk('Milk', 'en:milk'),
  eggs('Eggs', 'en:eggs'),
  fish('Fish', 'en:fish'),
  peanuts('Peanuts', 'en:peanuts'),
  treeNuts('Tree nuts', 'en:nuts'),
  soy('Soy', 'en:soybeans'),
  sulphites('Sulphites', 'en:sulphur-dioxide-and-sulphites'),
  sesame('Sesame', 'en:sesame-seeds'),
  mustard('Mustard', 'en:mustard');

  const Allergen(this.label, this.offTag);

  final String label;

  /// Open Food Facts allergen tag.
  final String offTag;

  static Allergen? fromOffTag(String tag) {
    for (final a in Allergen.values) {
      if (a.offTag == tag) return a;
    }
    return null;
  }
}

final _keywords = <Allergen, RegExp>{
  Allergen.gluten: RegExp(
    r'\b(wheat|maida|atta|suji|sooji|semolina|rava|rawa|dalia|barley|jau|'
    r'rye|oats?|malt|gluten|spelt|durum|seitan)\b',
    caseSensitive: false,
  ),
  Allergen.crustaceans: RegExp(
    r'\b(shrimps?|prawns?|crabs?|lobsters?|crustaceans?)\b',
    caseSensitive: false,
  ),
  Allergen.milk: RegExp(
    r'\b(milk|whey|casein(ate)?s?|lactose|butter|ghee|cream|cheese|paneer|'
    r'khoa|khoya|curd|yogh?urt|dahi|buttermilk|malai|dairy|milk solids)\b',
    caseSensitive: false,
  ),
  Allergen.eggs: RegExp(
    r'\b(eggs?|albumen|egg white|egg yolk)\b',
    caseSensitive: false,
  ),
  Allergen.fish: RegExp(
    r'\b(fish|anchov(y|ies)|tuna|sardines?|mackerel|salmon|cod)\b',
    caseSensitive: false,
  ),
  Allergen.peanuts: RegExp(
    r'\b(peanuts?|groundnuts?|moongphali)\b',
    caseSensitive: false,
  ),
  Allergen.treeNuts: RegExp(
    r'\b(almonds?|badam|cashews?|kaju|pistachios?|pista|walnuts?|akhrot|'
    r'hazelnuts?|pecans?|macadamia|brazil nuts?|tree nuts?|nuts?)\b',
    caseSensitive: false,
  ),
  Allergen.soy: RegExp(
    r'\b(soy|soya|soybeans?|soyabeans?)\b',
    caseSensitive: false,
  ),
  Allergen.sulphites: RegExp(
    r'\b(sulph?ites?|sulfites?|sulphur dioxide|sulfur dioxide|'
    r'(meta)?bisulph?ite|bisulfite)\b',
    caseSensitive: false,
  ),
  Allergen.sesame: RegExp(r'\b(sesame|til|gingelly)\b', caseSensitive: false),
  Allergen.mustard: RegExp(r'\b(mustard|sarson|rai)\b', caseSensitive: false),
};

/// Phrases that contain an allergen keyword but are not that allergen.
final _exceptions = <Allergen, RegExp>{
  Allergen.milk: RegExp(
    r'\b(cocoa butter|shea butter|coconut (milk|cream)|peanut butter|'
    r'nut butter|almond milk|oat milk|soya? milk|rice milk|cream of tartar|'
    r'ice cream cone|butterfly)\b',
    caseSensitive: false,
  ),
  Allergen.gluten: RegExp(
    r'\b(buckwheat|gluten[- ]free|oat[- ]free)\b',
    caseSensitive: false,
  ),
  Allergen.treeNuts: RegExp(
    r'\b(nutmeg|coconuts?|ground ?nuts?|peanuts?|pine nuts?|butternut|'
    r'doughnuts?|donuts?)\b',
    caseSensitive: false,
  ),
};

/// Sulphite additives (INS 220–228).
const sulphiteCodes = {
  'e220', 'e221', 'e222', 'e223', 'e224', 'e225', 'e226', 'e227', 'e228', //
};

/// Allergens mentioned in [text].
Set<Allergen> allergensIn(String text) {
  final found = <Allergen>{};
  for (final e in _keywords.entries) {
    final except = _exceptions[e.key];
    final cleaned = except == null ? text : text.replaceAll(except, ' ');
    if (e.value.hasMatch(cleaned)) found.add(e.key);
  }
  return found;
}

/// Splits a statement block into (contains, may contain) allergens.
/// e.g. "Contains wheat and milk. May contain traces of nuts."
(Set<Allergen>, Set<Allergen>) allergenStatements(String statements) {
  final lower = statements.toLowerCase();
  final mayIndex = RegExp(
    r'may\s+contain|traces?\s+of|manufactured\s+in\s+a\s+facility|'
    r'processed\s+in|same\s+(facility|line)',
  ).firstMatch(lower)?.start;
  final contains = mayIndex == null
      ? statements
      : statements.substring(0, mayIndex);
  final mayContain = mayIndex == null ? '' : statements.substring(mayIndex);
  return (allergensIn(contains), allergensIn(mayContain));
}
