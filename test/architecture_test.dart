// Enforces module boundaries from docs/ARCHITECTURE.md.
//
// The core modules must stay pure Dart: no Flutter, no UI, no platform code.
// That keeps scoring and validation testable, deterministic, and portable.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const pureModules = [
  'nutrition',
  'ingredients',
  'insights',
  'compare',
  'ai',
  'audit',
  'health',
];

const forbiddenImports = [
  'package:flutter/',
  'package:material_ui/',
  'package:cupertino_ui/',
  'package:food_scanner/ui/',
  'package:food_scanner/acquisition/',
  'package:flutter_secure_storage/',
  "'../ui/",
  "'../acquisition/",
  "'../data/",
  'dart:ui',
];

void main() {
  for (final module in pureModules) {
    test('lib/$module has no Flutter, UI or acquisition imports', () {
      final dir = Directory('lib/$module');
      expect(dir.existsSync(), isTrue, reason: 'lib/$module is missing');

      final violations = <String>[];
      final files = dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

      for (final file in files) {
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i].trim();
          if (!line.startsWith('import ') && !line.startsWith('export ')) {
            continue;
          }
          for (final forbidden in forbiddenImports) {
            if (line.contains(forbidden)) {
              violations.add('${file.path}:${i + 1}  $line');
            }
          }
        }
      }

      expect(violations, isEmpty, reason: violations.join('\n'));
    });
  }
}
