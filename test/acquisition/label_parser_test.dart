import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/label_entry.dart';
import 'package:food_scanner/acquisition/label_parser.dart';
import 'package:food_scanner/acquisition/ocr_text.dart';
import 'package:food_scanner/nutrition/category.dart';
import 'package:food_scanner/nutrition/grading.dart';
import 'package:food_scanner/nutrition/normalize.dart';
import 'package:food_scanner/nutrition/nutriscore_2023.dart';
import 'package:food_scanner/nutrition/nutrient.dart';

const _charW = 14.0;
const _cols = [20.0, 420.0, 580.0, 760.0];

/// Synthetic OCR output for a table, one line per cell (as ML Kit usually
/// returns separate columns). [jitter] tilts rows slightly.
List<OcrLine> table(
  List<List<String?>> rows, {
  double jitter = 0,
  bool merged = false,
}) {
  final out = <OcrLine>[];
  for (var i = 0; i < rows.length; i++) {
    final y = 100 + i * 44.0;
    if (merged) {
      // One line per row, cells padded to their columns.
      final buf = StringBuffer();
      for (var j = 0; j < rows[i].length; j++) {
        final cell = rows[i][j];
        if (cell == null) continue;
        final start = ((_cols[j] - _cols[0]) / _charW).round();
        while (buf.length < start) {
          buf.write(' ');
        }
        buf.write(cell);
      }
      final text = buf.toString();
      out.add(
        OcrLine(
          text,
          left: _cols[0],
          right: _cols[0] + text.length * _charW,
          top: y,
          bottom: y + 30,
        ),
      );
      continue;
    }
    for (var j = 0; j < rows[i].length; j++) {
      final cell = rows[i][j];
      if (cell == null) continue;
      final dy = jitter * j; // later columns sit a little lower
      out.add(
        OcrLine(
          cell,
          left: _cols[j],
          right: _cols[j] + cell.length * _charW,
          top: y + dy,
          bottom: y + dy + 30,
        ),
      );
    }
  }
  // OCR engines return blocks in no particular order.
  return out.reversed.toList();
}

const biscuit = [
  ['Nutritional Information', 'Per 100 g', 'Per serve (25 g)*', '%RDA**'],
  ['Energy (kcal)', '454', '113.5', '6%'],
  ['Protein (g)', '6.8', '1.7', null],
  ['Carbohydrate (g)', '76.7', '19.2', null],
  ['Total Sugars (g)', '25.6', '6.4', null],
  ['Added Sugars (g)', '24.4', '6.1', '12%'],
  ['Total Fat (g)', '13.2', '3.3', '5%'],
  ['Saturated Fat (g)', '6.3', '1.6', '7%'],
  ['Trans Fat (g)', '0.1', '0.03', '1%'],
  ['Cholesterol (mg)', '0', '0', null],
  ['Sodium (mg)', '352', '88', '4%'],
];

Map<LabelField, double> values(LabelExtraction e) => {
  for (final v in e.values.entries) v.key: v.value.value,
};

Map<LabelField, double> confidences(LabelExtraction e) => {
  for (final v in e.values.entries) v.key: v.value.confidence,
};

const biscuitExpected = {
  LabelField.energy: 454.0,
  LabelField.protein: 6.8,
  LabelField.carbohydrates: 76.7,
  LabelField.sugars: 25.6,
  LabelField.addedSugars: 24.4,
  LabelField.fat: 13.2,
  LabelField.saturatedFat: 6.3,
  LabelField.transFat: 0.1,
  LabelField.saltOrSodium: 352.0,
};

void main() {
  group('Indian biscuit label (per 100 g, per serve, %RDA)', () {
    test('separate column lines', () {
      final e = parseNutritionLabel(table(biscuit))!;
      expect(values(e), biscuitExpected);
      expect(e.per, Basis.per100g);
      expect(e.servingSize, 25);
      expect(e.servingUnit, 'g');
      expect(e.energyUnit, EnergyUnit.kcal);
      expect(e.saltMode, SaltMode.sodiumMg);
      expect(
        confidences(e).values.every((c) => c == ParseConfidence.column),
        isTrue,
      );
      expect(e.extractor, ValueSource.ocrLocal);
    });

    test('slightly tilted photo', () {
      final e = parseNutritionLabel(table(biscuit, jitter: 4))!;
      expect(values(e), biscuitExpected);
    });

    test('each row recognised as one line', () {
      final e = parseNutritionLabel(table(biscuit, merged: true))!;
      expect(values(e), biscuitExpected);
    });

    test('grades the same as typing the label', () {
      final e = parseNutritionLabel(table(biscuit))!;
      final c = confirmLabel(
        LabelDraft.fromExtraction(e).copyWith(productName: 'Glucose biscuit'),
        now: DateTime.utc(2026, 12, 5, 12),
        extraction: e,
      );
      expect(c.corrections, isEmpty);
      final r = gradeProduct(
        normalize(c.observation.toNutritionInput()),
        const CategoryDecision(ScoringCategory.general, CategorySource.user),
      );
      // 454 kcal → 1900 kJ → 5; sugars 25.6 → 7; sat fat 6.3 → 6;
      // salt 0.88 → 4. 22 points.
      expect(r.score, 22);
      expect(r.grade, Grade.e);
    });
  });

  test('look-alike characters are fixed and flagged', () {
    final rows = [
      for (final r in biscuit)
        [
          for (final c in r)
            c == '6.8'
                ? '6.B' // not fixable: stays out
                : c == '13.2'
                ? 'l3.2'
                : c == '6.3'
                ? '6.O'
                : c,
        ],
    ];
    final e = parseNutritionLabel(table(rows))!;
    final v = values(e);
    expect(v[LabelField.fat], 13.2);
    expect(v[LabelField.saturatedFat], 6.0);
    expect(v[LabelField.protein], 6); // "6.B" → 6
    final conf = confidences(e);
    expect(conf[LabelField.fat], closeTo(0.7, 1e-9));
    expect(conf[LabelField.saturatedFat], closeTo(0.7, 1e-9));
  });

  test('juice per 100 ml with a 200 ml serving', () {
    final e = parseNutritionLabel(
      table([
        ['Serving size: 200 ml', null, null, null],
        ['Nutrition facts', 'Per 100 ml', 'Per serve', '%RDA'],
        ['Energy (kcal)', '52', '104', '5%'],
        ['Carbohydrates (g)', '12.8', '25.6', null],
        ['of which Total Sugars (g)', '12.5', '25', null],
        ['of which Added Sugars (g)', '4.0', '8.0', '16%'],
        ['Protein (g)', '0.2', '0.4', null],
        ['Total Fat (g)', '0', '0', null],
        ['Sodium (mg)', '10', '20', null],
      ]),
    )!;
    expect(e.per, Basis.per100ml);
    expect(e.servingSize, 200);
    expect(e.servingUnit, 'ml');
    expect(values(e)[LabelField.sugars], 12.5);
    expect(values(e)[LabelField.addedSugars], 4.0);
    expect(values(e)[LabelField.saltOrSodium], 10);
  });

  test('columns are matched by position, whatever their order', () {
    // Only the per-100 column has a header.
    final one = parseNutritionLabel(
      table([
        ['Nutrition facts', 'Per 100 ml', null, null],
        ['Protein (g)', '0.2', '0.4', null],
      ]),
    )!;
    expect(values(one)[LabelField.protein], 0.2);

    // "Per serve" printed before "Per 100 g".
    final swapped = parseNutritionLabel(
      table([
        ['Nutrition', 'Per serve (20 g)', 'Per 100 g', '%RDA'],
        ['Energy (kcal)', '104', '520', '5%'],
        ['Protein (g)', '1.4', '7.0', null],
        ['Total Sugars (g)', '6.0', '30.0', null],
      ]),
    )!;
    expect(swapped.per, Basis.per100g);
    expect(values(swapped)[LabelField.energy], 520);
    expect(values(swapped)[LabelField.sugars], 30);
    expect(swapped.servingSize, 20);
  });

  test('values only per serve', () {
    final e = parseNutritionLabel(
      table([
        ['Nutrition Information', 'Per serve (30 g)', '%RDA', null],
        ['Energy (kcal)', '150', '7.5%', null],
        ['Protein (g)', '2.1', null, null],
        ['Total Sugars (g)', '0.5', null, null],
        ['Saturated Fat (g)', '3.0', '15%', null],
        ['Sodium (mg)', '210', '10%', null],
      ]),
    )!;
    expect(e.per, Basis.perServing);
    expect(e.servingSize, 30);
    expect(values(e)[LabelField.energy], 150);
    expect(values(e)[LabelField.saturatedFat], 3.0);
    expect(confidences(e)[LabelField.energy], ParseConfidence.servingColumn);
  });

  test('prefers kcal over kJ', () {
    final e = parseNutritionLabel(
      table([
        ['Per 100 g', null, null, null],
        ['Energy (kJ)', '2008', null, null],
        ['Energy (kcal)', '480', null, null],
        ['Protein (g)', '7', null, null],
      ]),
    )!;
    expect(e.energyUnit, EnergyUnit.kcal);
    expect(values(e)[LabelField.energy], 480);
  });

  test('energy in kJ only, and both units in one row', () {
    final kjOnly = parseNutritionLabel(
      table([
        ['Energy (kJ)', '2008'],
        ['Protein (g)', '7'],
      ]),
    )!;
    expect(kjOnly.energyUnit, EnergyUnit.kJ);
    expect(values(kjOnly)[LabelField.energy], 2008);

    final both = parseNutritionLabel(
      table([
        ['Energy', '2008 kJ / 480 kcal'],
        ['Protein', '7 g'],
      ]),
    )!;
    expect(both.energyUnit, EnergyUnit.kcal);
    expect(values(both)[LabelField.energy], 480);
  });

  test('salt in grams when sodium is not given', () {
    final e = parseNutritionLabel(
      table([
        ['Per 100 g', null],
        ['Salt (g)', '1.2'],
        ['Protein (g)', '7'],
      ]),
    )!;
    expect(e.saltMode, SaltMode.saltG);
    expect(values(e)[LabelField.saltOrSodium], 1.2);
  });

  test('no column headers: first number, lower confidence', () {
    final e = parseNutritionLabel(
      table([
        ['Energy', '480 kcal'],
        ['Protein', '7 g'],
        ['Fat', '19 g'],
        ['Carbohydrate', '70 g'],
      ]),
    )!;
    expect(e.per, Basis.per100g);
    expect(values(e)[LabelField.fat], 19);
    expect(confidences(e)[LabelField.protein], ParseConfidence.firstNumber);
  });

  test('"<0.5", implausible values and energy mismatch lower confidence', () {
    final e = parseNutritionLabel(
      table([
        ['Per 100 g', null],
        ['Energy (kcal)', '480'],
        ['Protein (g)', '7'],
        ['Carbohydrate (g)', '70'],
        ['Total Sugars (g)', '256'], // decimal point lost
        ['Total Fat (g)', '19'],
        ['Trans Fat (g)', '<0.5'],
      ]),
    )!;
    final c = confidences(e);
    expect(values(e)[LabelField.transFat], 0.5);
    expect(c[LabelField.transFat], ParseConfidence.lessThan);
    expect(c[LabelField.sugars], ParseConfidence.implausible);
    expect(c[LabelField.energy], ParseConfidence.column); // 480 ≈ 479

    final mismatch = parseNutritionLabel(
      table([
        ['Per 100 g', null],
        ['Energy (kcal)', '180'], // should be ~480
        ['Protein (g)', '7'],
        ['Carbohydrate (g)', '70'],
        ['Total Fat (g)', '19'],
      ]),
    )!;
    expect(confidences(mismatch)[LabelField.energy], 0.6);
    expect(confidences(mismatch)[LabelField.fat], 0.6);
  });

  test('text that is not a nutrition table gives nothing', () {
    expect(parseNutritionLabel(const []), isNull);
    expect(
      parseNutritionLabel(
        table([
          ['Best before 6 months', null],
          ['Manufactured by ABC Foods, Pune 411001', null],
          ['MRP Rs 30', null],
        ]),
      ),
      isNull,
    );
  });

  test('ingredients from a photo of the back of a pack', () {
    final lines = [
      const OcrLine(
        'Best before 6 months',
        left: 10,
        top: 10,
        right: 300,
        bottom: 40,
      ),
      const OcrLine(
        'INGREDIENTS: Wheat flour',
        left: 10,
        top: 60,
        right: 340,
        bottom: 90,
      ),
      const OcrLine(
        '(maida), Sugar,',
        left: 350,
        top: 62,
        right: 560,
        bottom: 92,
      ),
      const OcrLine(
        'Palm oil, Salt.',
        left: 10,
        top: 100,
        right: 220,
        bottom: 130,
      ),
    ];
    expect(
      ingredientsFromLines(lines),
      'Wheat flour (maida), Sugar, Palm oil, Salt.',
    );
    expect(readingOrder(lines), startsWith('Best before 6 months INGREDIENTS'));
    expect(ingredientsFromLines(const []), isEmpty);
  });

  test('OcrLine JSON round trip', () {
    const l = OcrLine('Protein (g) 7', left: 1, top: 2, right: 300, bottom: 30);
    final back = OcrLine.fromJson(l.toJson());
    expect(back.text, l.text);
    expect(back.right, 300);
  });
}
