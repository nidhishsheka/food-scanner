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

  /// Guessed from the product name (or 100 ml values). See [inferCategory].
  inferred,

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
    CategorySource.inferred =>
      matchedTag == null
          ? 'Guessed: tap to change if it\'s wrong'
          : 'Guessed from $matchedTag: tap to change if it\'s wrong',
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
  'en:chewing-gums',
  'en:sugar-free-chewing-gums',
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

/// Decides the scoring category. A user override always wins, then Open
/// Food Facts tags, then a guess from the name ([inferCategory]).
CategoryDecision decideCategory({
  ScoringCategory? userOverride,
  List<String> offTags = const [],
  String? productName,
  bool liquid = false,
}) {
  if (userOverride != null) {
    return CategoryDecision(userOverride, CategorySource.user);
  }
  if (offTags.isEmpty) {
    return inferCategory(productName, liquid: liquid) ??
        const CategoryDecision(ScoringCategory.general, CategorySource.assumed);
  }
  return classifyOffTags(offTags);
}

/// A keyword rule for [inferCategory]. [words] match whole words or
/// phrases anywhere in the name; [lastWords] only at the end, so
/// "Amul Cheese" is cheese but "Cheese Balls" isn't.
class _Rule {
  const _Rule(
    this.category, {
    this.words = const [],
    this.lastWords = const [],
  });

  final ScoringCategory category;
  final List<String> words;
  final List<String> lastWords;
}

const _rules = [
  _Rule(
    ScoringCategory.notApplicable,
    words: [
      'chewing gum',
      'bubble gum',
      'gum',
      'iodised salt',
      'iodized salt',
      'rock salt',
      'black salt',
      'vinegar',
      'baby food',
      'infant formula',
      'infant milk',
      'whey protein',
      'protein powder',
      'supplement',
      'beer',
      'wine',
      'whisky',
      'whiskey',
      'vodka',
      'rum',
      'gin',
      'brandy',
      'chilli powder',
      'chili powder',
      'turmeric powder',
      'haldi powder',
      'coriander powder',
      'jeera powder',
      'cumin powder',
      'garam masala',
      'pepper powder',
      'sweetener',
      'baking soda',
      'baking powder',
    ],
    lastWords: ['salt'],
  ),
  _Rule(
    ScoringCategory.water,
    words: [
      'mineral water',
      'packaged drinking water',
      'drinking water',
      'spring water',
    ],
  ),
  _Rule(
    ScoringCategory.fatsOilsNutsSeeds,
    words: [
      'oil',
      'ghee',
      'vanaspati',
      'margarine',
      'peanut butter',
      'almond butter',
      'fresh cream',
      'cooking cream',
      'whipping cream',
      'peanuts',
      'groundnuts',
      'almonds',
      'cashews',
      'cashew nuts',
      'walnuts',
      'pistachios',
      'mixed nuts',
      'dry fruits',
      'seeds',
      'kaju',
      'flaxseed',
      'chia',
    ],
    lastWords: ['butter', 'nuts', 'badam'],
  ),
  _Rule(
    ScoringCategory.cheese,
    words: [
      'paneer',
      'mozzarella',
      'cheddar',
      'parmesan',
      'gouda',
      'cheese slices',
      'cheese slice',
      'cheese spread',
      'cheese cubes',
      'cheese block',
      'processed cheese',
    ],
    lastWords: ['cheese'],
  ),
  _Rule(
    ScoringCategory.beverage,
    words: [
      'juice',
      'drink',
      'soft drink',
      'soda',
      'cola',
      'lemonade',
      'beverage',
      'milkshake',
      'lassi',
      'chaas',
      'buttermilk',
      'smoothie',
      'iced tea',
      'ice tea',
      'energy drink',
      'nectar',
      'sharbat',
      'squash',
      'flavoured milk',
      'flavored milk',
      'toned milk',
      'full cream milk',
      'skimmed milk',
      'double toned milk',
      'coconut water',
      'tonic water',
      'soda water',
      'flavoured water',
      'flavored water',
    ],
    lastWords: ['milk', 'shake', 'coffee', 'tea'],
  ),
  _Rule(
    ScoringCategory.redMeat,
    words: ['mutton', 'lamb', 'beef', 'pork', 'bacon', 'ham', 'salami'],
  ),
];

/// Guesses the category from the product name: chewing gum, salt and
/// spices aren't graded; drinks, cheese, fats/oils/nuts and red meat
/// have their own Nutri-Score rules. Values per 100 ml suggest a drink.
/// Returns null when there's nothing to go on. The user can always change
/// it; the result says it's a guess.
CategoryDecision? inferCategory(String? name, {bool liquid = false}) {
  final text =
      ' ${(name ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim()} ';
  final words = text.trim().split(' ');
  final last = words.isEmpty ? '' : words.last;
  if (text.trim().isNotEmpty) {
    for (final rule in _rules) {
      for (final w in rule.words) {
        if (text.contains(' $w ')) {
          return CategoryDecision(
            rule.category,
            CategorySource.inferred,
            matchedTag: '"$w" in the name',
          );
        }
      }
      if (rule.lastWords.contains(last)) {
        return CategoryDecision(
          rule.category,
          CategorySource.inferred,
          matchedTag: '"$last" in the name',
        );
      }
    }
  }
  if (liquid) {
    return const CategoryDecision(
      ScoringCategory.beverage,
      CategorySource.inferred,
      matchedTag: 'values given per 100 ml',
    );
  }
  return null;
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

  final exempt =
      first(_exempted) ??
      tags.where((t) => t.contains('chewing-gum')).firstOrNull;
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
