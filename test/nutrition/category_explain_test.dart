import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/nutrition/category.dart';
import 'package:food_scanner/nutrition/explain.dart';
import 'package:food_scanner/nutrition/grading.dart';
import 'package:food_scanner/nutrition/nutrient.dart';

import 'test_helpers.dart';

void main() {
  group('classifyOffTags', () {
    ScoringCategory cat(List<String> tags) => classifyOffTags(tags).category;

    test('common Indian product categories', () {
      expect(cat(['en:snacks', 'en:biscuits']), ScoringCategory.general);
      expect(cat(['en:beverages', 'en:sodas']), ScoringCategory.beverage);
      expect(cat(['en:dairies', 'en:milks']), ScoringCategory.beverage);
      expect(cat(['en:dairies', 'en:cheeses']), ScoringCategory.cheese);
      expect(cat(['en:fats', 'en:ghee']), ScoringCategory.fatsOilsNutsSeeds);
      expect(cat(['en:nuts', 'en:cashews']), ScoringCategory.fatsOilsNutsSeeds);
      expect(
        cat(['en:condiments', 'en:spices']),
        ScoringCategory.notApplicable,
      );
    });

    test('exceptions', () {
      expect(cat(['en:spices', 'en:iced-teas']), ScoringCategory.beverage);
      expect(cat(['en:beverages', 'en:soups']), ScoringCategory.general);
      expect(cat(['en:nuts', 'en:chestnuts']), ScoringCategory.general);
      expect(
        cat(['en:waters', 'en:spring-waters', 'en:flavored-waters']),
        isNot(ScoringCategory.water),
      );
      expect(cat(['en:waters', 'en:spring-waters']), ScoringCategory.water);
    });

    test('records which tag decided it', () {
      final d = classifyOffTags(['en:dairies', 'en:cheeses']);
      expect(d.source, CategorySource.offTags);
      expect(d.matchedTag, 'en:cheeses');
    });

    test('user override wins; no tags means assumed', () {
      expect(
        decideCategory(
          userOverride: ScoringCategory.beverage,
          offTags: ['en:biscuits'],
        ).source,
        CategorySource.user,
      );
      expect(decideCategory().source, CategorySource.assumed);
    });
  });

  group('explainGrade', () {
    const general = CategoryDecision(
      ScoringCategory.general,
      CategorySource.offTags,
    );

    test('a biscuit: headline then the biggest problems first', () {
      final lines = explainGrade(gradeProduct(facts(biscuit), general));
      expect(lines.first.kind, ExplanationKind.headline);
      expect(lines.first.text, 'Grade E, scored as a general food.');

      final negatives = lines
          .where((l) => l.kind == ExplanationKind.negative)
          .toList();
      expect(negatives.first.text, startsWith('Saturated fat 9 g: 8 of 10'));
      expect(
        negatives.any((l) => l.text.contains('Salt 0.88 g: 4 of 20 points')),
        isTrue,
      );
      expect(
        negatives.any((l) => l.text.contains('At or below 0.8 g')),
        isTrue,
      );
      expect(
        lines.any(
          (l) =>
              l.kind == ExplanationKind.info &&
              l.text.startsWith('Protein (7 g) isn\'t counted'),
        ),
        isTrue,
      );
    });

    test('a range says what is missing', () {
      final values = Map.of(biscuit)..remove(Nutrient.sodium);
      final r = gradeProduct(facts(values), general);
      final headline = explainGrade(r).first.text;
      expect(headline, contains('salt or sodium'));
      expect(headline, contains('missing'));
    });

    test('formatNumber', () {
      expect(formatNumber(5), '5');
      expect(formatNumber(0.875), '0.88');
      expect(formatNumber(12.50), '12.5');
      expect(formatNumber(2008.32), '2008.32');
    });
  });
}
