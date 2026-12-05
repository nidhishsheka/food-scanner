// Our Nutri-Score 2023 must reproduce Open Food Facts' results exactly.
// Fixture: test/fixtures/off_nutriscore_2023_parity.json
// (regenerate with scripts/extract_off_parity.py).

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/nutrition/category.dart';
import 'package:food_scanner/nutrition/nutriscore_2023.dart';

ScoringCategory _category(Map<String, dynamic> c) {
  if (c['water'] == true) return ScoringCategory.water;
  if (c['beverage'] == true) return ScoringCategory.beverage;
  if (c['fat_oil_nuts_seeds'] == true) {
    return ScoringCategory.fatsOilsNutsSeeds;
  }
  if (c['cheese'] == true) return ScoringCategory.cheese;
  if (c['red_meat'] == true) return ScoringCategory.redMeat;
  return ScoringCategory.general;
}

double? _d(Object? v) => (v as num?)?.toDouble();

NutriScoreInput _input(Map<String, dynamic> i) {
  var sugars = _d(i['sugars_g']);
  var saturatedFat = _d(i['saturated_fat_g']);
  // Same special cases as Open Food Facts (and grading.dart).
  if (sugars == null && _d(i['carbohydrates_g']) == 0) sugars = 0;
  if (saturatedFat == null && _d(i['fat_g']) == 0) saturatedFat = 0;
  return NutriScoreInput(
    energyKj: _d(i['energy_kj']),
    sugars: sugars,
    saturatedFat: saturatedFat,
    fat: _d(i['fat_g']),
    salt: _d(i['salt_g']),
    fibre: _d(i['fiber_g']),
    protein: _d(i['proteins_g']),
    fvlPercent: _d(i['fruits_vegetables_legumes_percent']),
    nonNutritiveSweeteners: (i['non_nutritive_sweeteners'] as num?)?.toInt(),
  );
}

void main() {
  final fixture =
      jsonDecode(
            File(
              'test/fixtures/off_nutriscore_2023_parity.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final cases = (fixture['cases'] as List).cast<Map<String, dynamic>>();

  test('fixture has cases', () {
    expect(cases.length, greaterThan(40));
  });

  for (final c in cases) {
    test('parity: ${c['name']}', () {
      final category = _category(c['category'] as Map<String, dynamic>);
      final result = computeNutriScore2023(
        _input(c['input'] as Map<String, dynamic>),
        category,
      );
      final expected = c['expected'] as Map<String, dynamic>;

      expect(result.score, expected['score'], reason: 'score');
      expect(result.grade.name, expected['grade'], reason: 'grade');
      expect(
        result.proteinCounted,
        expected['count_proteins'],
        reason: 'protein counted',
      );

      final points = (expected['points'] as Map).cast<String, Object?>();
      for (final entry in points.entries) {
        final component = result.components.where(
          (x) => x.id.offId == entry.key,
        );
        expect(component, isNotEmpty, reason: 'component ${entry.key}');
        expect(
          component.first.points,
          entry.value,
          reason: 'points for ${entry.key}',
        );
      }
    });
  }
}
