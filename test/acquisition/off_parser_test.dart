import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/barcode.dart';
import 'package:food_scanner/acquisition/off_parser.dart';
import 'package:food_scanner/nutrition/category.dart';
import 'package:food_scanner/nutrition/grading.dart';
import 'package:food_scanner/nutrition/normalize.dart';
import 'package:food_scanner/nutrition/nutriscore_2023.dart';
import 'package:food_scanner/nutrition/nutrient.dart';
import 'package:food_scanner/nutrition/nutrition_facts.dart';

Map<String, dynamic> fixture(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync())
        as Map<String, dynamic>;

final fetchedAt = DateTime.utc(2026, 12, 5);

void main() {
  group('barcode', () {
    test('normalizes spaces and dashes', () {
      expect(normalizeBarcode(' 890-1234 567890 '), '8901234567890');
    });

    test('validates check digits', () {
      expect(isValidGtin('8901234567890'), isTrue); // EAN-13
      expect(isValidGtin('8901234567891'), isFalse);
      expect(isValidGtin('4006381333931'), isTrue);
      expect(isValidGtin('96385074'), isTrue); // EAN-8
      expect(isValidGtin('036000291452'), isTrue); // UPC-A
      expect(isValidGtin('12345'), isFalse);
      expect(isValidGtin('abc'), isFalse);
      expect(isValidGtin(''), isFalse);
    });
  });

  group('parseOffResponse', () {
    test('not found', () {
      final r = parseOffResponse(
        fixture('off_v2_product_not_found.json'),
        fetchedAt: fetchedAt,
      );
      expect(r, isA<OffNotFound>());
    });

    test('found: identity, categories and provenance', () {
      final r = parseOffResponse(
        fixture('off_v2_product_found.json'),
        fetchedAt: fetchedAt,
      );
      expect(r, isA<OffFound>());
      final o = (r as OffFound).observation;
      expect(o.barcode, '0200000000034');
      expect(o.productName, 'Some product');
      expect(o.brand, isNull);
      expect(o.categoriesTags, contains('en:biscuits'));
      expect(o.basis, Basis.per100g);
      expect(o.servingSize, 10);
      expect(o.source, ValueSource.off);
      expect(o.observedAt, fetchedAt);
      expect(o.rawJson, isNotNull);
      expect(o.nutrients.every((n) => n.source == ValueSource.off), isTrue);
      expect(o.packSize, 100);
      expect(o.packUnit, 'g');
      expect(o.offAdditiveTags, ['en:e100', 'en:e322', 'en:e322i']);
      expect(o.offAllergenTags, contains('en:milk'));
      expect(o.offTraceTags, isEmpty);
      expect(o.ingredientsText, contains('soy lecithin'));
    });

    test('found: nutrients normalise to the right values', () {
      final o =
          (parseOffResponse(
                    fixture('off_v2_product_found.json'),
                    fetchedAt: fetchedAt,
                  )
                  as OffFound)
              .observation;
      final f = normalize(o.toNutritionInput());
      expect(f[Nutrient.energyKj], 400);
      expect(f[Nutrient.energyKcal], 140.5);
      expect(f[Nutrient.sugars], 12.5);
      expect(f[Nutrient.saturatedFat], 5.6);
      expect(f[Nutrient.sodium], 20.08); // OFF stores sodium in g
      expect(f[Nutrient.salt], 0.0502);
      expect(f[Nutrient.addedSugars], 0);
      expect(o.fvlPercent, 58.3); // from OFF's own Nutri-Score input
    });

    test('inconsistent OFF data is flagged, not silently graded', () {
      // This OFF test product declares 12.5 g sugars but 10.5 g carbohydrate.
      final o =
          (parseOffResponse(
                    fixture('off_v2_product_found.json'),
                    fetchedAt: fetchedAt,
                  )
                  as OffFound)
              .observation;
      final r = gradeProduct(
        normalize(o.toNutritionInput()),
        decideCategory(offTags: o.categoriesTags),
      );
      expect(r.issues.map((i) => i.code), contains('sugars_exceed_carbs'));
      expect(r.missing, [RequiredInput.sugars]);
      expect(r.grade, isNull);
    });

    test('without the inconsistent value, our score matches OFF', () {
      final json = fixture('off_v2_product_found.json');
      final o = (parseOffResponse(json, fetchedAt: fetchedAt) as OffFound)
          .observation;
      final input = o.toNutritionInput();
      final r = gradeProduct(
        normalize(
          NutritionInput(
            basis: input.basis,
            servingSize: input.servingSize,
            servingUnit: input.servingUnit,
            fvlPercent: input.fvlPercent,
            nonNutritiveSweeteners: input.nonNutritiveSweeteners,
            nutrients: [
              for (final n in input.nutrients)
                if (n.nutrient != Nutrient.carbohydrates) n,
            ],
          ),
        ),
        decideCategory(offTags: o.categoriesTags),
      );
      final off =
          ((json['product'] as Map)['nutriscore'] as Map)['2023'] as Map;
      expect(r.status, GradeStatus.graded);
      expect(r.score, off['score']);
      expect(r.grade, Grade.fromLetter(off['grade'] as String));
    });

    test('per-serving only data, string numbers and beverages', () {
      final r = parseOffResponse({
        'code': '8901234567890',
        'status': 1,
        'product': {
          'product_name': '  ',
          'generic_name': 'Mango drink',
          'brands': 'Brand A, Brand B',
          'categories_tags': ['en:beverages', 'en:fruit-juices'],
          'nutrition_data_per': 'serving',
          'serving_quantity': '200',
          'serving_quantity_unit': 'ml',
          'nutriments': {
            'energy-kcal_serving': 120,
            'sugars_serving': '28',
            'proteins_serving': 0,
            'salt_serving': 0.02,
            'saturated-fat_serving': 0,
          },
        },
      }, fetchedAt: fetchedAt);
      final o = (r as OffFound).observation;
      expect(o.productName, 'Mango drink');
      expect(o.brand, 'Brand A');
      expect(o.basis, Basis.per100ml);
      expect(o.servingUnit, 'ml');
      expect(o.nutrients.every((n) => n.per == Basis.perServing), isTrue);

      final f = normalize(o.toNutritionInput());
      expect(f[Nutrient.energyKcal], 60);
      expect(f[Nutrient.sugars], 14);
      expect(f.isLiquid, isTrue);
      expect(f.issues, isEmpty); // ml for a liquid is not an assumption
    });

    test('missing nutriments give an observation with no values', () {
      final r = parseOffResponse({
        'code': '8901234567890',
        'status': 1,
        'product': {'product_name': 'Mystery snack'},
      }, fetchedAt: fetchedAt);
      final o = (r as OffFound).observation;
      expect(o.nutrients, isEmpty);
      expect(o.categoriesTags, isEmpty);
      final input = o.toNutritionInput();
      expect(input, isA<NutritionInput>());
    });
  });
}
