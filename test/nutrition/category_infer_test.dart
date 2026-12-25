import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/nutrition/category.dart';

ScoringCategory? guess(String name, {bool liquid = false}) =>
    inferCategory(name, liquid: liquid)?.category;

void main() {
  test('names that say what the product is', () {
    expect(
      guess('Real Fruit Power Mixed Fruit Juice'),
      ScoringCategory.beverage,
    );
    expect(guess('Amul Masti Buttermilk'), ScoringCategory.beverage);
    expect(guess('Amul Taaza Toned Milk'), ScoringCategory.beverage);
    expect(guess('Fortune Sunflower Oil'), ScoringCategory.fatsOilsNutsSeeds);
    expect(guess('Amul Pure Ghee'), ScoringCategory.fatsOilsNutsSeeds);
    expect(guess('Amul Butter'), ScoringCategory.fatsOilsNutsSeeds);
    expect(guess('Pintola Peanut Butter'), ScoringCategory.fatsOilsNutsSeeds);
    expect(guess('Amul Cheese Slices'), ScoringCategory.cheese);
    expect(guess('Fresh Paneer'), ScoringCategory.cheese);
    expect(guess('Tata Salt'), ScoringCategory.notApplicable);
    expect(guess('Center Fresh Chewing Gum'), ScoringCategory.notApplicable);
    expect(guess('Bisleri Packaged Drinking Water'), ScoringCategory.water);
  });

  test('look-alikes are not caught', () {
    expect(guess('Cheese Balls'), isNull);
    expect(guess('Britannia Butter Cookies'), isNull);
    expect(guess('Dairy Milk Silk'), isNull);
    expect(guess('Salted Peanuts'), ScoringCategory.fatsOilsNutsSeeds);
    expect(guess('Kurkure Masala Munch'), isNull);
    expect(guess('Kwality Walls Ice Cream'), isNull);
    expect(guess('Milk Bikis'), isNull);
    expect(guess('Salt and Pepper Chips'), isNull);
  });

  test('100 ml values suggest a drink when the name says nothing', () {
    final d = inferCategory('Happy Fizz', liquid: true)!;
    expect(d.category, ScoringCategory.beverage);
    expect(d.source, CategorySource.inferred);
    expect(d.explanation, contains('per 100 ml'));
    expect(inferCategory('', liquid: false), isNull);
  });

  test('decideCategory: override, then Open Food Facts, then the name', () {
    expect(
      decideCategory(productName: 'Mango juice').source,
      CategorySource.inferred,
    );
    expect(
      decideCategory(
        offTags: const ['en:biscuits'],
        productName: 'Mango juice',
      ).category,
      ScoringCategory.general,
    );
    expect(
      decideCategory(productName: 'Biscuits').source,
      CategorySource.assumed,
    );
  });

  test('chewing gum tags in either form are not graded', () {
    for (final tag in ['en:chewing-gum', 'en:chewing-gums']) {
      expect(
        classifyOffTags(['en:snacks', 'en:confectioneries', tag]).category,
        ScoringCategory.notApplicable,
      );
    }
  });
}
