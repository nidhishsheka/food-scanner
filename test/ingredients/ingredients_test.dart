import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/ingredients/additives.dart';
import 'package:food_scanner/ingredients/allergens.dart';
import 'package:food_scanner/ingredients/analysis.dart';
import 'package:food_scanner/ingredients/ingredient_parser.dart';

const glucoseBiscuit =
    'Ingredients: Wheat Flour (Atta) (68%), Sugar, Edible Vegetable Oil '
    '(Palm), Invert Sugar Syrup, Milk Solids (1%), Raising Agents [503(ii), '
    '500(ii)], Iodised Salt, Emulsifiers [Soya Lecithin (322(i)), 471], Dough '
    'Conditioner (223), Artificial Flavouring Substances - Milk & Vanilla. '
    'Contains Wheat, Milk, Soy. May contain traces of Nuts.';

const noodles =
    'Noodles: Wheat Flour (Atta), Palm Oil, Iodised Salt, Wheat Gluten, '
    'Thickeners (508 & 412), Acidity Regulators (501(i) & 500(i)) and '
    'Humectant (451(i)). Masala Tastemaker: Mixed Spices (27.4%) (Onion '
    'Powder, Coriander, Chilli Powder, Turmeric, Garlic Powder, Cumin, '
    'Nutmeg), Hydrolysed Groundnut Protein, Sugar, Flavour Enhancer (635), '
    'Starch. Contains Wheat, Nut. May contain Milk, Mustard, Oat and Soy.';

Set<String> codes(IngredientAnalysis a) => {
  for (final x in a.additives) x.code,
};

void main() {
  group('additive codes', () {
    test('normalise INS and E forms', () {
      expect(normalizeAdditiveCode('INS 503(ii)'), 'e503ii');
      expect(normalizeAdditiveCode('E503ii'), 'e503ii');
      expect(normalizeAdditiveCode('503 (ii)'), 'e503ii');
      expect(normalizeAdditiveCode('e-322'), 'e322');
      expect(normalizeAdditiveCode('150d'), 'e150d');
      expect(normalizeAdditiveCode('sugar'), isNull);
      expect(normalizeAdditiveCode('52'), isNull);
    });

    test('lookup has names, classes and EFSA findings', () {
      expect(additiveCount, greaterThan(500));
      final benzoate = lookupAdditive('INS 211')!;
      expect(benzoate.name, 'Sodium benzoate');
      expect(benzoate.classNames, ['Preservative']);
      expect(benzoate.overexposureRisk, OverexposureRisk.high);
      expect(benzoate.ins, 'INS 211');
      expect(lookupAdditive('955')!.nonNutritiveSweetener, isTrue);
      expect(lookupAdditive('503(ii)')!.display, 'E503(ii)');
      expect(lookupAdditive('en:e330')!.name, 'Citric acid');
      // Unknown sub-type falls back to the base additive.
      expect(lookupAdditive('e471x')!.display, 'E471');
      expect(lookupAdditive('9999'), isNull);
    });
  });

  group('parseIngredients', () {
    test('glucose biscuit', () {
      final list = parseIngredients(glucoseBiscuit);
      expect(list.first.name, 'Wheat Flour');
      expect(list.first.percent, 68);
      expect(list.first.children.single.name, 'Atta');
      final milk = list.firstWhere((i) => i.name == 'Milk Solids');
      expect(milk.percent, 1);
      final raising = list.firstWhere((i) => i.name == 'Raising Agents');
      expect(raising.additiveCodes, ['e503ii', 'e500ii']);
      expect(raising.children, isEmpty);
      final emulsifiers = list.firstWhere((i) => i.name == 'Emulsifiers');
      expect(emulsifiers.additiveCodes, ['e471']);
      expect(emulsifiers.children.single.name, 'Soya Lecithin');
      expect(emulsifiers.children.single.additiveCodes, ['e322i']);
      // The allergen statement is not an ingredient.
      expect(list.any((i) => i.name.contains('Contains')), isFalse);
    });

    test('codes joined by & or "and", section headings', () {
      final list = parseIngredients(noodles);
      expect(list.first.name, 'Wheat Flour');
      final thick = list.firstWhere((i) => i.name == 'Thickeners');
      expect(thick.additiveCodes, ['e508', 'e412']);
      final spices = list.firstWhere((i) => i.name == 'Mixed Spices');
      expect(spices.percent, 27.4);
      expect(spices.children, hasLength(7));
    });

    test('decimal commas and unclosed brackets do not break it', () {
      final list = parseIngredients('Sugar (2,5%), Cocoa (solids, butter');
      expect(list.first.percent, 2.5);
      expect(list, hasLength(2));
    });
  });

  group('analyzeIngredients', () {
    test('glucose biscuit', () {
      final a = analyzeIngredients(glucoseBiscuit);
      expect(codes(a), {'e503ii', 'e500ii', 'e322i', 'e471', 'e223'});
      final raising = a.additives.firstWhere((x) => x.code == 'e503ii');
      expect(raising.function, 'Raising Agents');
      expect(raising.ins, 'INS 503(ii)');
      expect(a.allergens, {
        Allergen.gluten,
        Allergen.milk,
        Allergen.soy,
        Allergen.sulphites,
      });
      expect(a.traces, {Allergen.treeNuts});
      expect(a.sugarNames, ['Sugar', 'Invert sugar']);
      expect(a.palmOil, isTrue);
      expect(a.hydrogenatedFat, isFalse);
      expect(a.wholeGrainFirst, isTrue); // atta
      expect(a.refinedFlourFirst, isFalse);
      expect(a.firstIngredient, 'Wheat Flour');
    });

    test('instant noodles: groundnut, nutmeg, may-contain list', () {
      final a = analyzeIngredients(noodles);
      expect(
        codes(a),
        containsAll(<String>[
          'e508',
          'e412',
          'e501i',
          'e500i',
          'e451i',
          'e635',
        ]),
      );
      expect(
        a.allergens,
        containsAll(<Allergen>[Allergen.gluten, Allergen.peanuts]),
      );
      // "Contains ... Nut" counts; nutmeg alone would not.
      expect(a.allergens, contains(Allergen.treeNuts));
      expect(a.traces, {Allergen.milk, Allergen.mustard, Allergen.soy});
    });

    test('words that look like allergens but are not', () {
      final a = analyzeIngredients(
        'Sugar, Cocoa Butter, Coconut Milk Powder, Nutmeg, Buckwheat, '
        'Peanut Butter',
      );
      expect(a.allergens, {Allergen.peanuts});
    });

    test('diet drink: sweeteners and EFSA overexposure finding', () {
      final a = analyzeIngredients(
        'Carbonated water, acidity regulators (330, 331), sweeteners (955, '
        '950), preservative (211)',
      );
      expect(a.hasNonNutritiveSweetener, isTrue);
      expect(a.overexposureRisk.map((x) => x.code).toList(), ['e211']);
      expect(a.sugarNames, isEmpty);
    });

    test('refined flour and hydrogenated fat', () {
      final a = analyzeIngredients(
        'Refined Wheat Flour (Maida), Hydrogenated Vegetable Fat, Sugar, '
        'Liquid Glucose, Salt',
      );
      expect(a.refinedFlourFirst, isTrue);
      expect(a.wholeGrainFirst, isFalse);
      expect(a.hydrogenatedFat, isTrue);
      expect(a.sugarNames, ['Sugar', 'Liquid glucose']);
    });

    test('Open Food Facts tags are merged in', () {
      final a = analyzeIngredients(
        'Sugar, cocoa',
        offAdditiveTags: ['en:e322'],
        offAllergenTags: ['en:milk'],
        offTraceTags: ['en:nuts', 'en:milk'],
      );
      expect(codes(a), {'e322'});
      expect(a.allergens, {Allergen.milk});
      expect(a.traces, {Allergen.treeNuts}); // milk already contained
    });

    test('empty text', () {
      final a = analyzeIngredients('');
      expect(a.ingredients, isEmpty);
      expect(a.firstIngredient, isNull);
    });
  });
}
