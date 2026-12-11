// Measures the label reader against the dataset.
//
//   dart run scripts/evaluate_label_reader.dart [dataset_dir]
//
// Needs dataset/test_dataset.csv (true values) and, for each product,
// dataset/ocr/<id>.json (recognised text, copied from the app's "What the
// reader saw" panel). Products without an OCR file are skipped.

import 'dart:convert';
import 'dart:io';

import 'package:food_scanner/acquisition/label_evaluation.dart';
import 'package:food_scanner/acquisition/ocr_text.dart';

void main(List<String> args) {
  final dir = args.isEmpty ? 'dataset' : args.first;
  final csv = File('$dir/test_dataset.csv');
  if (!csv.existsSync()) {
    stderr.writeln('Not found: ${csv.path}');
    exitCode = 1;
    return;
  }
  final rows = parseCsv(csv.readAsStringSync());

  final ocr = <String, List<OcrLine>>{};
  final ocrDir = Directory('$dir/ocr');
  if (ocrDir.existsSync()) {
    for (final f in ocrDir.listSync().whereType<File>()) {
      if (!f.path.endsWith('.json')) continue;
      final id = f.uri.pathSegments.last.replaceAll('.json', '');
      final json = jsonDecode(f.readAsStringSync()) as List;
      ocr[id] = [
        for (final l in json) OcrLine.fromJson(l as Map<String, dynamic>),
      ];
    }
  }

  if (ocr.isEmpty) {
    stdout.writeln(
      'No recognised text yet. Add files to $dir/ocr/<id>.json '
      '(see dataset/README.md).',
    );
    return;
  }

  stdout.write(evaluateLabelReader(rows, ocr).toText());
}
