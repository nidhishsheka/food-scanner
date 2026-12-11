import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/label_entry.dart';
import 'package:food_scanner/acquisition/label_evaluation.dart';

import 'label_parser_test.dart' as fixtures;

const header =
    'id,barcode,product_name,brand,category,net_quantity,net_unit,basis,'
    'energy_kcal,energy_kj,protein_g,carbohydrate_g,total_sugars_g,'
    'added_sugars_g,total_fat_g,saturated_fat_g,trans_fat_g,fibre_g,'
    'sodium_mg,serving_size,serving_unit,servings_per_pack,ingredients_text,'
    'allergen_statement,front_claims,veg_mark,in_off,photo_front,photo_back,'
    'photo_nutrition,photo_ingredients,photo_barcode,collected_on,city,'
    'entered_by,notes';

String row(String id, {String sugars = '25.6', String notes = ''}) =>
    '$id,8901234567890,Glucose biscuit,Brand,biscuits,100,g,per_100g,'
    '454,,6.8,76.7,$sugars,24.4,13.2,6.3,0.1,,352,25,g,4,'
    '"Wheat flour, sugar, edible vegetable oil (palm), INS 503(ii)",'
    '"Contains wheat","high energy;no cholesterol",veg,no,,,,,,'
    '2026-12-06,Udupi,Nid,"$notes"';

void main() {
  test('parseCsv handles quotes, commas and newlines inside fields', () {
    final rows = parseCsv(
      '$header\n${row('001', notes: 'two\nlines, "quoted"')}\n',
    );
    expect(rows, hasLength(1));
    expect(rows.first['ingredients_text'], contains('INS 503(ii)'));
    expect(rows.first['front_claims'], 'high energy;no cholesterol');
    expect(rows.first['notes'], 'two\nlines, quoted');
    expect(rows.first['sodium_mg'], '352');
  });

  test('truthFromRow converts kJ to kcal and skips empty cells', () {
    final t = truthFromRow({
      'energy_kj': '2008',
      'protein_g': '7',
      'fibre_g': '',
    });
    expect(t[LabelField.energy], closeTo(479.92, 0.01));
    expect(t[LabelField.protein], 7);
    expect(t.containsKey(LabelField.fibre), isFalse);
  });

  test('a correctly read label scores 100%', () {
    final report = evaluateLabelReader(parseCsv('$header\n${row('001')}\n'), {
      '001': fixtures.table(fixtures.biscuit),
    });
    expect(report.products, 1);
    expect(report.perfect, 1);
    expect(report.mistakes, isEmpty);
    expect(report.fields[LabelField.sugars]!.recall, 1);
    expect(report.toText(), contains('Fully correct labels: 1 / 1'));
  });

  test('wrong values and products without OCR are reported', () {
    final report = evaluateLabelReader(
      parseCsv(
        '$header\n${row('001', sugars: '26.5')}\n${row('002')}\n'
        '${row('003')}\n',
      ),
      {
        '001': fixtures.table(fixtures.biscuit),
        '002': fixtures.table([
          ['Best before 6 months', null],
        ]),
        // 003 has no OCR file: skipped
      },
    );
    expect(report.products, 2);
    expect(report.perfect, 0);
    expect(report.notRead, ['002']);
    final m = report.mistakes.single;
    expect(m.field, LabelField.sugars);
    expect(m.truth, 26.5);
    expect(m.read, 25.6);
    final sugars = report.fields[LabelField.sugars]!;
    expect(sugars.inTruth, 2);
    expect(sugars.correct, 0);
    expect(report.toText(), contains('No table found in: 002'));
  });

  test('per-serving readings are compared per 100', () {
    final report = evaluateLabelReader(
      parseCsv(
        '$header\n'
        '001,,X,,,,,per_100g,500,,7,,,,,10,,,700,30,g,,,,,,,,,,,,,,,\n',
      ),
      {
        '001': fixtures.table([
          ['Nutrition', 'Per serve (30 g)', null, null],
          ['Energy (kcal)', '150', null, null],
          ['Protein (g)', '2.1', null, null],
          ['Saturated Fat (g)', '3.0', null, null],
          ['Sodium (mg)', '210', null, null],
        ]),
      },
    );
    expect(report.mistakes, isEmpty);
    expect(report.perfect, 1);
  });
}
