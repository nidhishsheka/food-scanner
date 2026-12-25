// Measures the label reader against the hand-checked dataset.
// Pure Dart; used by scripts/evaluate_label_reader.dart.
//
// Ground truth: dataset/test_dataset.csv (values per 100 g/ml, as printed).
// Reader input: dataset/ocr/<id>.json (recognised lines, copied from the
// app's "What the reader saw" panel).

import 'label_entry.dart';
import 'label_parser.dart';
import 'ocr_text.dart';

import '../nutrition/nutrient.dart';

/// Parses CSV with quoted fields (commas, quotes and newlines inside quotes).
List<Map<String, String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        field.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      row.add(field.toString());
      field.clear();
    } else if (c == '\n' || c == '\r') {
      if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(field.toString());
      field.clear();
      if (row.any((f) => f.isNotEmpty)) rows.add(row);
      row = <String>[];
    } else {
      field.write(c);
    }
  }
  row.add(field.toString());
  if (row.any((f) => f.isNotEmpty)) rows.add(row);
  if (rows.isEmpty) return const [];

  final header = rows.first.map((h) => h.trim()).toList();
  return [
    for (final r in rows.skip(1))
      {
        for (var i = 0; i < header.length; i++)
          header[i]: i < r.length ? r[i].trim() : '',
      },
  ];
}

/// Dataset column for each field, in the units the reader reports
/// (energy in kcal, sodium in mg).
const datasetColumns = {
  LabelField.protein: 'protein_g',
  LabelField.carbohydrates: 'carbohydrate_g',
  LabelField.sugars: 'total_sugars_g',
  LabelField.addedSugars: 'added_sugars_g',
  LabelField.fat: 'total_fat_g',
  LabelField.saturatedFat: 'saturated_fat_g',
  LabelField.transFat: 'trans_fat_g',
  LabelField.fibre: 'fibre_g',
  LabelField.saltOrSodium: 'sodium_mg',
};

/// The true per-100 values for one dataset product.
Map<LabelField, double> truthFromRow(Map<String, String> row) {
  double? n(String key) => double.tryParse(row[key] ?? '');
  final kcal = n('energy_kcal') ?? n('energy_kj')?.let((kj) => kj / 4.184);
  return {
    LabelField.energy: ?kcal,
    for (final e in datasetColumns.entries) e.key: ?n(e.value),
  };
}

/// The reader's values converted to per 100, kcal and mg sodium.
Map<LabelField, (double, double)> readValues(LabelExtraction e) {
  final perServing = e.per == Basis.perServing;
  final size = e.servingSize;
  final out = <LabelField, (double, double)>{};
  for (final entry in e.values.entries) {
    var v = entry.value.value;
    if (perServing) {
      if (size == null || size <= 0) continue;
      v = v * 100 / size;
    }
    if (entry.key == LabelField.energy && e.energyUnit == EnergyUnit.kJ) {
      v = v / 4.184;
    }
    if (entry.key == LabelField.saltOrSodium && e.saltMode == SaltMode.saltG) {
      v = v * 400;
    }
    out[entry.key] = (v, entry.value.confidence);
  }
  return out;
}

/// Same value, allowing for label rounding and unit conversion.
bool closeEnough(double read, double truth) =>
    (read - truth).abs() <=
    [0.05, truth.abs() * 0.02].reduce((a, b) => a > b ? a : b);

class FieldStats {
  int inTruth = 0;
  int read = 0;
  int correct = 0;
  double confidenceCorrect = 0;
  double confidenceWrong = 0;

  int get wrong => read - correct;

  /// Share of true values the reader got right.
  double get recall => inTruth == 0 ? 0 : correct / inTruth;

  /// Share of the reader's values that were right.
  double get precision => read == 0 ? 0 : correct / read;
}

class Mistake {
  const Mistake(this.id, this.field, this.truth, this.read, this.confidence);
  final String id;
  final LabelField field;
  final double? truth;
  final double? read;
  final double? confidence;
}

class EvaluationReport {
  final fields = {for (final f in LabelField.values) f: FieldStats()};
  final mistakes = <Mistake>[];
  final notRead = <String>[];
  int products = 0;
  int perfect = 0;

  String toText() {
    String pct(double x) => '${(x * 100).toStringAsFixed(0)}%'.padLeft(5);
    String conf(double sum, int n) =>
        n == 0 ? '   - ' : (sum / n).toStringAsFixed(2).padLeft(5);

    final b = StringBuffer()
      ..writeln('Label reader: $labelParserVersion')
      ..writeln('Products evaluated: $products')
      ..writeln(
        'Fully correct labels: $perfect / $products'
        '${products == 0 ? '' : ' (${pct(perfect / products).trim()})'}',
      )
      ..writeln('No table found: ${notRead.length}')
      ..writeln()
      ..writeln(
        '${'Field'.padRight(22)} truth  read  right  recall  precision'
        '  conf(right) conf(wrong)',
      );
    for (final e in fields.entries) {
      final s = e.value;
      if (s.inTruth == 0 && s.read == 0) continue;
      b.writeln(
        '${e.key.label.padRight(22)} '
        '${'${s.inTruth}'.padLeft(5)} ${'${s.read}'.padLeft(5)} '
        '${'${s.correct}'.padLeft(6)}   ${pct(s.recall)}      ${pct(s.precision)}'
        '        ${conf(s.confidenceCorrect, s.correct)}       '
        '${conf(s.confidenceWrong, s.wrong)}',
      );
    }
    if (notRead.isNotEmpty) {
      b
        ..writeln()
        ..writeln('No table found in: ${notRead.join(', ')}');
    }
    if (mistakes.isNotEmpty) {
      b
        ..writeln()
        ..writeln('Mistakes:');
      for (final m in mistakes) {
        b.writeln(
          '  ${m.id.padRight(6)} ${m.field.label.padRight(22)} '
          'truth ${m.truth?.toStringAsFixed(2) ?? '—'}  '
          'read ${m.read?.toStringAsFixed(2) ?? '—'}'
          '${m.confidence == null ? '' : '  (conf ${m.confidence})'}',
        );
      }
    }
    return b.toString();
  }
}

/// Evaluates the reader on each product that has recognised text.
EvaluationReport evaluateLabelReader(
  List<Map<String, String>> rows,
  Map<String, List<OcrLine>> ocrById,
) {
  final report = EvaluationReport();
  for (final row in rows) {
    final id = row['id'] ?? '';
    final lines = ocrById[id];
    if (lines == null) continue;
    report.products++;

    final truth = truthFromRow(row);
    final extraction = parseNutritionLabel(lines);
    if (extraction == null) {
      report.notRead.add(id);
      for (final f in truth.keys) {
        report.fields[f]!.inTruth++;
      }
      continue;
    }
    final read = readValues(extraction);

    var allRight = true;
    for (final f in LabelField.values) {
      final t = truth[f];
      final r = read[f];
      final s = report.fields[f]!;
      if (t != null) s.inTruth++;
      if (r != null) s.read++;
      if (t != null && r != null && closeEnough(r.$1, t)) {
        s.correct++;
        s.confidenceCorrect += r.$2;
      } else if (t != null || r != null) {
        if (r != null) s.confidenceWrong += r.$2;
        allRight = false;
        report.mistakes.add(Mistake(id, f, t, r?.$1, r?.$2));
      }
    }
    if (allRight) report.perfect++;
  }
  return report;
}

extension<T extends Object> on T {
  R let<R>(R Function(T) f) => f(this);
}
