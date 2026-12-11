import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/observation.dart';
import 'package:food_scanner/acquisition/product_source.dart';
import 'package:food_scanner/app/alternatives_service.dart';
import 'package:food_scanner/compare/compare.dart';
import 'package:food_scanner/data/memory_product_repository.dart';
import 'package:food_scanner/nutrition/category.dart';
import 'package:food_scanner/nutrition/grading.dart';
import 'package:food_scanner/nutrition/nutriscore_2023.dart';
import 'package:food_scanner/nutrition/nutrient.dart';
import 'package:food_scanner/nutrition/nutrition_facts.dart';

import '../nutrition/test_helpers.dart';

const general = CategoryDecision(
  ScoringCategory.general,
  CategorySource.offTags,
);

const oats = <Nutrient, double>{
  Nutrient.energyKcal: 389,
  Nutrient.protein: 13.2,
  Nutrient.carbohydrates: 66,
  Nutrient.sugars: 1,
  Nutrient.addedSugars: 0,
  Nutrient.fat: 7,
  Nutrient.saturatedFat: 1.2,
  Nutrient.fibre: 10,
  Nutrient.sodium: 6,
};

Observation obs(
  String barcode,
  String name,
  Map<Nutrient, double> values, {
  List<String> tags = const ['en:snacks', 'en:biscuits'],
}) => Observation(
  source: ValueSource.off,
  observedAt: DateTime.utc(2026, 12, 5),
  barcode: barcode,
  productName: name,
  categoriesTags: tags,
  basis: Basis.per100g,
  nutrients: [
    for (final e in values.entries)
      RawNutrient(
        nutrient: e.key,
        value: e.value,
        unit: e.key.unit,
        per: Basis.per100g,
        source: ValueSource.off,
      ),
  ],
);

class FakeSearch implements ProductSearch {
  FakeSearch(this.result);
  final SearchResult result;
  String? lastTag;

  @override
  Future<SearchResult> searchCategory(String categoryTag) async {
    lastTag = categoryTag;
    return result;
  }
}

/// Biscuit variants, from worse to better.
const marie = <Nutrient, double>{
  Nutrient.energyKcal: 440,
  Nutrient.sugars: 20,
  Nutrient.saturatedFat: 5,
  Nutrient.sodium: 300,
  Nutrient.protein: 7,
  Nutrient.fibre: 2,
};
const digestive = <Nutrient, double>{
  Nutrient.energyKcal: 400,
  Nutrient.sugars: 8,
  Nutrient.saturatedFat: 1.5,
  Nutrient.sodium: 200,
  Nutrient.protein: 9,
  Nutrient.fibre: 8,
};

void main() {
  group('compareProducts', () {
    test('biscuit vs oats', () {
      final a = facts(biscuit);
      final b = facts(oats);
      final c = compareProducts(
        factsA: a,
        gradeA: gradeProduct(a, general),
        factsB: b,
        gradeB: gradeProduct(b, general),
      );
      expect(c.overall, Better.b);
      expect(c.warnings, isEmpty);
      expect(
        c.betterIn(Better.b),
        containsAll(<Nutrient>[
          Nutrient.energyKcal,
          Nutrient.sugars,
          Nutrient.addedSugars,
          Nutrient.saturatedFat,
          Nutrient.sodium,
          Nutrient.fibre,
          Nutrient.protein,
        ]),
      );
      expect(c.betterIn(Better.a), isEmpty);
    });

    test('small differences are "about the same"; missing is unknown', () {
      final a = facts(const {Nutrient.sugars: 10, Nutrient.sodium: 300});
      final b = facts(const {
        Nutrient.sugars: 10.3,
        Nutrient.sodium: 305,
        Nutrient.fibre: 3,
      });
      final c = compareProducts(
        factsA: a,
        gradeA: gradeProduct(a, general),
        factsB: b,
        gradeB: gradeProduct(b, general),
      );
      final rows = {for (final r in c.rows) r.nutrient: r.better};
      expect(rows[Nutrient.sugars], Better.same);
      expect(rows[Nutrient.sodium], Better.same);
      expect(rows[Nutrient.fibre], Better.unknown);
      expect(rows.containsKey(Nutrient.protein), isFalse);
      expect(c.overall, Better.unknown); // neither has a single grade
    });

    test('warns when comparing different kinds of product', () {
      final a = facts(biscuit);
      final b = facts(const {
        Nutrient.energyKcal: 42,
        Nutrient.sugars: 10.6,
      }, basis: Basis.per100ml);
      final c = compareProducts(
        factsA: a,
        gradeA: gradeProduct(a, general),
        factsB: b,
        gradeB: gradeProduct(
          b,
          const CategoryDecision(ScoringCategory.beverage, CategorySource.user),
        ),
      );
      expect(c.warnings, hasLength(2));
      expect(c.warnings.first, contains('General food and Beverage'));
    });
  });

  group('rankAlternatives', () {
    GradeResult g(Map<Nutrient, double> v) => gradeProduct(facts(v), general);

    test('keeps better grades, best first, and drops worse ones', () {
      final current = g(marie);
      final ranked = rankAlternatives(current, [
        Alternative('worse', g(biscuit)),
        Alternative('oats', g(oats)),
        Alternative('digestive', g(digestive)),
      ]);
      expect(ranked.map((x) => x.item).toList(), ['oats', 'digestive']);
      expect(ranked.first.grade.grade, Grade.a);
    });

    test('same grade counts only with fewer points', () {
      final current = g(digestive);
      final slightlyBetter = Map.of(digestive)..[Nutrient.sodium] = 0;
      final ranked = rankAlternatives(current, [
        Alternative('same', g(digestive)),
        Alternative('fewer points', g(slightlyBetter)),
      ]);
      expect(ranked.map((x) => x.item).toList(), ['fewer points']);
    });
  });

  group('AlternativesService', () {
    test('combines scanned products and Open Food Facts results', () async {
      final repo = MemoryProductRepository();
      final current = await repo.saveObservation(
        obs('8900000000001', 'Marie', marie),
      );
      await repo.recordScan(current);
      final scanned = await repo.saveObservation(
        obs('8900000000002', 'Digestive', digestive),
      );
      await repo.recordScan(scanned);
      // Scanned but a different category: ignored.
      await repo.recordScan(
        await repo.saveObservation(
          obs('8900000000003', 'Oats', oats, tags: ['en:cereals']),
        ),
      );

      final search = FakeSearch(
        SearchFound([
          obs('8900000000001', 'Marie', marie), // the product itself
          obs('8900000000004', 'Oat biscuit', oats),
          obs('8900000000005', 'Cream biscuit', biscuit),
        ], total: 120),
      );
      final r = await AlternativesService(
        repository: repo,
        search: search,
      ).find(current);

      expect(search.lastTag, 'en:biscuits');
      expect(r.categoryLabel, 'Biscuits');
      expect(r.considered, 3); // digestive, oat biscuit, cream biscuit
      expect(r.items.map((x) => x.item.productName).toList(), [
        'Oat biscuit',
        'Digestive',
      ]);
      expect(r.notice, isNull);
    });

    test('offline: scanned products only, with a notice', () async {
      final repo = MemoryProductRepository();
      final current = await repo.saveObservation(
        obs('8900000000001', 'Marie', marie),
      );
      final r = await AlternativesService(
        repository: repo,
        search: FakeSearch(const SearchFailed('x', offline: true)),
      ).find(current);
      expect(r.items, isEmpty);
      expect(r.notice, contains('offline'));
    });

    test('no category: says why the search is limited', () async {
      final repo = MemoryProductRepository();
      final current = await repo.saveObservation(
        obs('8900000000001', 'Local snack', marie, tags: const []),
      );
      final r = await AlternativesService(repository: repo).find(current);
      expect(r.categoryTag, isNull);
      expect(r.notice, contains('no Open Food Facts category'));
    });

    test('category labels', () {
      expect(
        categoryTagLabel('en:biscuits-and-crackers'),
        'Biscuits and crackers',
      );
    });
  });
}
