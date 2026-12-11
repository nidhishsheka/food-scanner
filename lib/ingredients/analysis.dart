// What an ingredient list tells us. Pure Dart.
// docs/INSIGHTS_SPEC.md describes how each finding is used.

import 'additives.dart';
import 'allergens.dart';
import 'ingredient_parser.dart';

/// An additive as it appears on this label.
class AdditiveMention {
  const AdditiveMention({required this.code, this.additive, this.labelClass});

  /// Normalised code, e.g. `e503ii`.
  final String code;

  /// Null when the code isn't in the data set.
  final Additive? additive;

  /// The class the label gives it, e.g. "Raising agents".
  final String? labelClass;

  /// "INS 503(ii)".
  String get ins => additive?.ins ?? _insFromCode(code);

  /// What it does: the label's class, else the data set's.
  String? get function {
    final classNames = additive?.classNames ?? const <String>[];
    return labelClass ?? (classNames.isEmpty ? null : classNames.join(', '));
  }
}

class IngredientAnalysis {
  const IngredientAnalysis({
    required this.ingredients,
    required this.additives,
    required this.allergens,
    required this.traces,
    required this.sugarNames,
    required this.palmOil,
    required this.hydrogenatedFat,
    required this.refinedFlourFirst,
    required this.wholeGrainFirst,
  });

  final List<Ingredient> ingredients;
  final List<AdditiveMention> additives;

  /// From the ingredients and the label's "Contains" statement.
  final Set<Allergen> allergens;

  /// From "May contain" / "Manufactured in a facility that…".
  final Set<Allergen> traces;

  /// Distinct sugar ingredients, e.g. ["Sugar", "Liquid glucose"].
  final List<String> sugarNames;
  final bool palmOil;
  final bool hydrogenatedFat;
  final bool refinedFlourFirst;
  final bool wholeGrainFirst;

  String? get firstIngredient =>
      ingredients.isEmpty ? null : ingredients.first.name;

  bool get hasNonNutritiveSweetener =>
      additives.any((a) => a.additive?.nonNutritiveSweetener ?? false);

  List<AdditiveMention> get overexposureRisk => [
    for (final a in additives)
      if (a.additive?.overexposureRisk == OverexposureRisk.high) a,
  ];
}

final _sugar = RegExp(
  r'\b(sugar|sucrose|glucose|dextrose|fructose|invert (sugar|syrup)|'
  r'liquid glucose|glucose syrup|corn syrup|maltodextrin|malt extract|'
  r'honey|jaggery|gur|khand|misri|molasses|treacle|maple syrup|'
  r'brown sugar|icing sugar|cane sugar|date syrup|golden syrup)\b',
  caseSensitive: false,
);

/// Not added sugars despite the word.
final _notSugar = RegExp(
  r'sugar[- ]free|no added sugar|sugar alcohol|sugar substitute',
  caseSensitive: false,
);

final _palm = RegExp(
  r'\b(palm|palmolein|palm olein|palm kernel)\b',
  caseSensitive: false,
);

final _hydrogenated = RegExp(
  r'hydrogenated|vanaspati|hydrogenated vegetable fat',
  caseSensitive: false,
);

final _refinedFlour = RegExp(
  r'\b(maida|refined wheat flour|refined flour|all[- ]purpose flour|'
  r'white flour)\b',
  caseSensitive: false,
);

final _wholeGrain = RegExp(
  r'\b(whole ?wheat|whole ?grain|atta|wholemeal|oats|rolled oats|millets?|'
  r'ragi|jowar|bajra|brown rice|barley|quinoa|dalia)\b',
  caseSensitive: false,
);

/// Analyses an ingredient list.
///
/// Open Food Facts tags, when present, are added to what is found in the
/// text (OFF has its own, multilingual parser).
IngredientAnalysis analyzeIngredients(
  String text, {
  List<String> offAdditiveTags = const [],
  List<String> offAllergenTags = const [],
  List<String> offTraceTags = const [],
}) {
  final ingredients = parseIngredients(text);
  final (_, statements) = splitStatements(text);

  // Additives: codes in the text, with the label's class, then OFF's tags.
  final mentions = <String, AdditiveMention>{};
  void addFrom(Ingredient ing, String? labelClass) {
    final isClass = additiveClassWords.hasMatch(ing.name);
    final cls = isClass ? ing.name : labelClass;
    for (final code in ing.additiveCodes) {
      mentions.putIfAbsent(
        code,
        () => AdditiveMention(
          code: code,
          additive: lookupAdditive(code),
          labelClass: cls,
        ),
      );
    }
    for (final c in ing.children) {
      addFrom(c, cls);
    }
  }

  for (final ing in ingredients) {
    addFrom(ing, null);
  }
  for (final tag in offAdditiveTags) {
    final code = tag.startsWith('en:') ? tag.substring(3) : tag;
    mentions.putIfAbsent(
      code,
      () => AdditiveMention(code: code, additive: lookupAdditive(tag)),
    );
  }

  // Allergens.
  final names = [
    for (final i in ingredients)
      for (final x in i.all) x.name,
  ].join(', ');
  final (stated, mayContain) = allergenStatements(statements);
  final allergens = {
    ...allergensIn(names),
    ...stated,
    for (final t in offAllergenTags) ?Allergen.fromOffTag(t),
    if (mentions.keys.any(sulphiteCodes.contains)) Allergen.sulphites,
  };
  final traces = {
    ...mayContain,
    for (final t in offTraceTags) ?Allergen.fromOffTag(t),
  }..removeAll(allergens);

  // Sugars, fats, flour.
  final sugarNames = <String>{};
  for (final i in ingredients) {
    for (final x in i.all) {
      final cleaned = x.name.replaceAll(_notSugar, ' ');
      final m = _sugar.firstMatch(cleaned);
      if (m != null) sugarNames.add(_capitalise(m.group(0)!));
    }
  }

  final all = text.toLowerCase();
  final first = ingredients.isEmpty
      ? ''
      : '${ingredients.first.name} ${ingredients.first.children.join(' ')}';

  return IngredientAnalysis(
    ingredients: ingredients,
    additives: mentions.values.toList(),
    allergens: allergens,
    traces: traces,
    sugarNames: sugarNames.toList(),
    palmOil: _palm.hasMatch(all),
    hydrogenatedFat: _hydrogenated.hasMatch(all),
    refinedFlourFirst: _refinedFlour.hasMatch(first),
    wholeGrainFirst:
        _wholeGrain.hasMatch(first) && !_refinedFlour.hasMatch(first),
  );
}

String _insFromCode(String code) {
  final m = RegExp(
    r'^e(\d+)([a-h]?)((?:i{1,3}|iv|v|vi{1,3}|ix|x)?)$',
  ).firstMatch(code);
  if (m == null) return code.toUpperCase();
  final roman = m[3]!;
  return 'INS ${m[1]}${m[2]}${roman.isEmpty ? '' : '($roman)'}';
}

String _capitalise(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1).toLowerCase()}';
