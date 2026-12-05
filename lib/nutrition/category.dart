/// Which Nutri-Score rules apply. See docs/SCORING_SPEC.md §4.
enum ScoringCategory {
  general('general', 'General food'),
  cheese('cheese', 'Cheese'),
  redMeat('red_meat', 'Red meat product'),
  fatsOilsNutsSeeds('fats_oils_nuts_seeds', 'Fats, oils, nuts and seeds'),
  beverage('beverage', 'Beverage'),
  water('water', 'Water'),
  notApplicable('not_applicable', 'Not covered by Nutri-Score');

  const ScoringCategory(this.id, this.label);

  final String id;
  final String label;

  bool get isBeverage => this == beverage || this == water;

  static ScoringCategory? fromId(String? id) {
    for (final c in ScoringCategory.values) {
      if (c.id == id) return c;
    }
    return null;
  }
}

enum CategorySource {
  /// From Open Food Facts category tags.
  offTags,

  /// Chosen by the user.
  user,

  /// No information; general food assumed.
  assumed,
}

/// The category used for scoring, and why.
class CategoryDecision {
  const CategoryDecision(this.category, this.source, {this.matchedTag});

  final ScoringCategory category;
  final CategorySource source;

  /// The tag that decided it, when [source] is [CategorySource.offTags].
  final String? matchedTag;

  String get explanation => switch (source) {
    CategorySource.user => 'Chosen by you',
    CategorySource.assumed => 'Assumed: the product has no category',
    CategorySource.offTags =>
      matchedTag == null
          ? 'From Open Food Facts categories'
          : 'From Open Food Facts category "$matchedTag"',
  };
}

const _exempted = [
  'en:alcoholic-beverages',
  'en:baby-foods',
  'en:baby-milks',
  'en:chewing-gum',
  'en:food-additives',
  'en:dietary-supplements',
  'en:meal-replacements',
  'en:salts',
  'en:spices',
  'en:sugar-substitutes',
  'en:vinegars',
  'en:non-food-products',
];

const _notExempted = [
  'en:tea-based-beverages',
  'en:iced-teas',
  'en:herbal-tea-beverages',
  'en:coffee-beverages',
  'en:coffee-drinks',
];

const _beverages = ['en:beverages', 'en:beverage-preparations'];

const _notBeverages = ['en:meal-replacement', 'en:soups'];

const _alwaysBeverages = [
  'en:milks',
  'en:plant-based-milk-alternatives',
  'en:dairy-drinks',
  'en:plant-based-beverages',
  'en:tea-based-beverages',
  'en:iced-teas',
  'en:herbal-tea-beverages',
  'en:coffee-beverages',
  'en:coffee-drinks',
  'en:coffees',
  'en:herbal-teas',
  'en:teas',
];

const _fatsOilsNutsSeeds = [
  'en:fats',
  'en:creams',
  'en:seeds',
  'en:nuts',
  'en:peanuts',
  'en:nut-butters',
  'en:peanut-butters',
];

const _redMeat = [
  'en:beef',
  'en:veal',
  'en:pork',
  'en:lamb',
  'en:mutton',
  'en:goat-meat',
  'en:hams',
  'en:bacons',
];

/// Decides the scoring category. A user override always wins.
CategoryDecision decideCategory({
  ScoringCategory? userOverride,
  List<String> offTags = const [],
}) {
  if (userOverride != null) {
    return CategoryDecision(userOverride, CategorySource.user);
  }
  if (offTags.isEmpty) {
    return const CategoryDecision(
      ScoringCategory.general,
      CategorySource.assumed,
    );
  }
  return classifyOffTags(offTags);
}

/// Maps Open Food Facts category tags to a scoring category.
/// Order and rules follow docs/SCORING_SPEC.md §4.
CategoryDecision classifyOffTags(List<String> tags) {
  final set = tags.toSet();
  String? first(List<String> candidates) {
    for (final c in candidates) {
      if (set.contains(c)) return c;
    }
    return null;
  }

  CategoryDecision found(ScoringCategory c, String? tag) =>
      CategoryDecision(c, CategorySource.offTags, matchedTag: tag);

  final exempt = first(_exempted);
  if (exempt != null && first(_notExempted) == null) {
    return found(ScoringCategory.notApplicable, exempt);
  }

  if (set.contains('en:spring-waters') &&
      !set.contains('en:flavored-waters') &&
      !set.contains('en:flavoured-waters')) {
    return found(ScoringCategory.water, 'en:spring-waters');
  }

  final always = first(_alwaysBeverages);
  if (always != null) return found(ScoringCategory.beverage, always);

  final beverage = first(_beverages);
  if (beverage != null && first(_notBeverages) == null) {
    return found(ScoringCategory.beverage, beverage);
  }

  if (set.contains('en:cheeses') && !set.contains('fr:fromages-blancs')) {
    return found(ScoringCategory.cheese, 'en:cheeses');
  }

  final fat = first(_fatsOilsNutsSeeds);
  if (fat != null && !set.contains('en:chestnuts')) {
    return found(ScoringCategory.fatsOilsNutsSeeds, fat);
  }

  final meat = first(_redMeat);
  if (meat != null) return found(ScoringCategory.redMeat, meat);

  return found(ScoringCategory.general, null);
}
