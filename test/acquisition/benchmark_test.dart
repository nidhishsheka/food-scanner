import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/benchmark.dart';
import 'package:food_scanner/acquisition/label_entry.dart';
import 'package:food_scanner/acquisition/label_evaluation.dart';
import 'package:food_scanner/acquisition/observation.dart';
import 'package:food_scanner/nutrition/category.dart';
import 'package:food_scanner/nutrition/nutrient.dart';
import 'package:food_scanner/nutrition/nutrition_facts.dart';

import 'label_evaluation_test.dart' show header, row;
import 'label_parser_test.dart' as fixtures;

Observation confirmed() => Observation(
  source: ValueSource.manual,
  observedAt: DateTime.utc(2026, 12, 20),
  barcode: '8901234567890',
  productName: 'Glucose biscuit',
  brand: 'Brand',
  basis: Basis.per100g,
  claims: const ['high_protein'],
  nutrients: [
    for (final (n, v, u) in [
      (Nutrient.energyKcal, 454.0, 'kcal'),
      (Nutrient.protein, 6.8, 'g'),
      (Nutrient.sugars, 25.6, 'g'),
      (Nutrient.salt, 0.88, 'g'),
    ])
      RawNutrient(
        nutrient: n,
        value: v,
        unit: u,
        per: Basis.per100g,
        source: ValueSource.manual,
        verified: true,
      ),
  ],
);

void main() {
  test('a record keeps checked values in dataset columns and round-trips', () {
    final r = buildBenchmarkRecord(
      id: '8901234567890-1',
      confirmed: confirmed(),
      now: DateTime.utc(2026, 12, 20, 10),
      appVersion: '0.8.0',
      labelLines: fixtures.table(fixtures.biscuit),
      photos: const {'nutrition': '8901234567890-1_nutrition.jpg'},
      category: const CategoryDecision(
        ScoringCategory.general,
        CategorySource.user,
      ),
      openFoodFacts: confirmed(),
      corrections: 2,
    );
    expect(r.truth['energy_kcal'], 454);
    expect(r.truth['sodium_mg'], closeTo(352, 0.01));
    expect(r.claims, ['high_protein']);

    final back = BenchmarkRecord.fromJson(
      jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>,
    );
    expect(back.toJson(), r.toJson());
    expect(back.labelLines.length, r.labelLines.length);
    expect(r.toJson()['format'], benchmarkFormat);
  });

  test('evaluation: values, grade agreement, calibration, Open Food Facts', () {
    final rows = parseCsv(
      '$header\n${row('001')}\n${row('002', sugars: '30')}\n',
    );
    final lines = fixtures.table(fixtures.biscuit);
    final cases = [
      BenchmarkCase.fromCsv(rows[0], lines),
      BenchmarkCase.fromCsv(rows[1], lines),
      BenchmarkCase(
        id: 'off-only',
        truth: truthFromRow(rows[0]),
        lines: const [],
        openFoodFacts: {...truthFromRow(rows[0]), LabelField.sugars: 20},
      ),
    ];
    final report = evaluateBenchmark(cases);
    expect(report.reader.products, 2);
    expect(report.reader.perfect, 1);
    expect(report.reader.mistakes.single.field, LabelField.sugars);
    expect(report.gradesCompared, 2);
    expect(report.gradeSame, 2);
    expect(report.bins.fold<int>(0, (n, b) => n + b.read), greaterThan(0));
    expect(report.offProducts, 1);
    expect(report.offCompared[LabelField.sugars], 1);
    expect(report.offAgree[LabelField.sugars], 0);

    final md = report.toMarkdown();
    expect(md, contains('# Benchmark report'));
    expect(md, contains('Fully correct labels: **1** (50%)'));
    expect(md, contains('| 002 | of which sugars |'));
  });
}
