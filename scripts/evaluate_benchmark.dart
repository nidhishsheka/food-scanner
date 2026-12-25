// Evaluates the label reader, grades and label check on the benchmark.
//
//   dart run scripts/evaluate_benchmark.dart [dataset_dir]
//
// Reads:
//   dataset/ipfb/**/*.json   records exported from the app (benchmark mode);
//                            a file may hold one record or a list
//   dataset/test_dataset.csv + dataset/ocr/<id>.json   hand-entered rows
// Writes dataset/REPORT.md and prints it.

import 'dart:convert';
import 'dart:io';

import 'package:food_scanner/acquisition/benchmark.dart';
import 'package:food_scanner/acquisition/label_evaluation.dart';
import 'package:food_scanner/acquisition/ocr_text.dart';

void main(List<String> args) {
  final dir = args.isEmpty ? 'dataset' : args.first;
  final cases = <BenchmarkCase>[];
  final seen = <String>{};

  final ipfb = Directory('$dir/ipfb');
  if (ipfb.existsSync()) {
    for (final f in ipfb.listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.json')) continue;
      Object? json;
      try {
        json = jsonDecode(f.readAsStringSync());
      } on FormatException catch (e) {
        stderr.writeln('Skipping ${f.path}: $e');
        continue;
      }
      final records = switch (json) {
        final List<dynamic> l => l,
        {'records': final List<dynamic> l} => l,
        final Map<String, dynamic> m => [m],
        _ => const <dynamic>[],
      };
      for (final r in records) {
        if (r is! Map<String, dynamic> || r['format'] != benchmarkFormat) {
          continue;
        }
        final record = BenchmarkRecord.fromJson(r);
        if (seen.add(record.id)) cases.add(BenchmarkCase.fromRecord(record));
      }
    }
  }

  final csv = File('$dir/test_dataset.csv');
  if (csv.existsSync()) {
    for (final row in parseCsv(csv.readAsStringSync())) {
      final id = row['id'] ?? '';
      final ocr = File('$dir/ocr/$id.json');
      if (id.isEmpty || !ocr.existsSync() || !seen.add(id)) continue;
      final lines = [
        for (final l in jsonDecode(ocr.readAsStringSync()) as List)
          OcrLine.fromJson(l as Map<String, dynamic>),
      ];
      cases.add(BenchmarkCase.fromCsv(row, lines));
    }
  }

  if (cases.isEmpty) {
    stdout.writeln(
      'No benchmark data yet. Export records from the app (About → Help '
      'build the benchmark) into $dir/ipfb/. See $dir/README.md.',
    );
    return;
  }

  final report = evaluateBenchmark(
    cases,
  ).toMarkdown(generatedAt: DateTime.now());
  File('$dir/REPORT.md').writeAsStringSync(report);
  stdout
    ..write(report)
    ..writeln()
    ..writeln('Written to $dir/REPORT.md');
}
