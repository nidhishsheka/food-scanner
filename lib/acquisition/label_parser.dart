// Reads a nutrition table from OCR lines. Pure Dart, deterministic.
//
// Indian labels (FSSAI format) are tables:
//
//   Nutritional Information   Per 100 g   Per serve (30 g)   %RDA*
//   Energy (kcal)             480         144                7%
//   Protein (g)               7.0         2.1
//   ...
//
// OCR engines return the label column and the value columns as separate
// lines, so rows are rebuilt from positions first, then each value is
// assigned to the column whose header it sits under.
//
// Every value gets a confidence (0–1). Low-confidence values are
// highlighted for the user to check. Nothing here decides a grade.

import 'dart:math' as math;

import '../nutrition/nutrient.dart';
import 'label_entry.dart';
import 'ocr_text.dart';

const labelParserVersion = 'label-parser-0.1';

/// Confidence levels, from best to worst evidence.
abstract final class ParseConfidence {
  /// Value found under the matching column header.
  static const column = 0.9;

  /// Value under a "per serve" header (no per-100 column found).
  static const servingColumn = 0.85;

  /// No column headers; first number after the nutrient name.
  static const firstNumber = 0.65;

  /// Characters had to be fixed (e.g. "7.O" → "7.0").
  static const fixedPenalty = 0.2;

  /// "<0.5" style values.
  static const lessThan = 0.6;

  /// Implausible value (e.g. 250 g of sugar per 100 g).
  static const implausible = 0.3;
}

/// A rebuilt table row, with an x position for every character.
class _Row {
  _Row(List<OcrLine> lines) : lines = [...lines]..sort(_byLeft) {
    final buf = StringBuffer();
    for (var i = 0; i < this.lines.length; i++) {
      final l = this.lines[i];
      if (i > 0) {
        buf.write(' ');
        xs.add((this.lines[i - 1].right + l.left) / 2);
        lineOf.add(-1);
      }
      final n = l.text.length;
      for (var c = 0; c < n; c++) {
        buf.write(l.text[c]);
        xs.add(l.left + (c + 0.5) / n * (l.right - l.left));
        lineOf.add(i);
      }
    }
    raw = buf.toString();
    text = _fixDigits(raw);
  }

  static int _byLeft(OcrLine a, OcrLine b) => a.left.compareTo(b.left);

  final List<OcrLine> lines;
  final xs = <double>[];

  /// Index into [lines] for each character (-1 for joining spaces).
  final lineOf = <int>[];

  /// As recognised.
  late final String raw;

  /// With look-alike characters next to digits fixed (same length as [raw]).
  late final String text;

  double get centerY =>
      lines.map((l) => l.centerY).reduce((a, b) => a + b) / lines.length;

  double xAt(int start, int end) {
    if (xs.isEmpty) return 0;
    final mid = ((start + end) ~/ 2).clamp(0, xs.length - 1);
    return xs[mid];
  }

  /// Horizontal extent of a header match. When the match sits in a short
  /// line of its own (a header cell), the whole cell is the column;
  /// otherwise just the matched text.
  (double, double) spanOf(int start, int end) {
    final i = lineOf[start.clamp(0, lineOf.length - 1)];
    if (i >= 0) {
      final l = lines[i];
      if (l.text.trim().length <= 24) return (l.left, l.right);
    }
    return (xs[start], xs[(end - 1).clamp(0, xs.length - 1)]);
  }

  /// True when [start, end) needed a character fix.
  bool fixedIn(int start, int end) =>
      raw.substring(start, end) != text.substring(start, end);
}

/// Replaces O/o → 0 and l/I/| → 1 when they touch a digit or a decimal
/// point next to a digit; "," between digits → ".". Keeps the length.
String _fixDigits(String s) {
  final chars = s.split('');
  bool digitAt(int i) =>
      i >= 0 && i < chars.length && RegExp(r'[0-9]').hasMatch(chars[i]);
  bool numericNeighbour(int i) =>
      digitAt(i - 1) ||
      digitAt(i + 1) ||
      (i - 1 >= 0 && chars[i - 1] == '.' && digitAt(i - 2)) ||
      (i + 1 < chars.length && chars[i + 1] == '.' && digitAt(i + 2));

  // Two passes so "lO" next to a digit becomes "10".
  for (var pass = 0; pass < 2; pass++) {
    for (var i = 0; i < chars.length; i++) {
      final c = chars[i];
      if ((c == 'O' || c == 'o') && numericNeighbour(i)) {
        // Don't touch words like "of" or "to".
        final wordChar =
            (i + 1 < chars.length &&
                RegExp(r'[A-Za-z]').hasMatch(chars[i + 1])) ||
            (i - 1 >= 0 && RegExp(r'[A-Za-z]').hasMatch(chars[i - 1]));
        if (!wordChar) chars[i] = '0';
      } else if ((c == 'l' || c == 'I' || c == '|') && numericNeighbour(i)) {
        final wordChar =
            (i + 1 < chars.length &&
                RegExp(r'[A-Za-z]').hasMatch(chars[i + 1])) ||
            (i - 1 >= 0 && RegExp(r'[A-Za-z]').hasMatch(chars[i - 1]));
        if (!wordChar) chars[i] = '1';
      } else if (c == ',' && digitAt(i - 1) && digitAt(i + 1)) {
        chars[i] = '.';
      }
    }
  }
  return chars.join();
}

/// Groups lines whose vertical centres are close into rows, top to bottom.
List<_Row> _rows(List<OcrLine> lines) {
  final usable = lines.where((l) => l.text.trim().isNotEmpty).toList()
    ..sort((a, b) => a.centerY.compareTo(b.centerY));
  if (usable.isEmpty) return const [];

  final heights = usable.map((l) => l.height).toList()..sort();
  final median = heights[heights.length ~/ 2];
  final tolerance = math.max(median * 0.5, 1.0);

  final groups = <List<OcrLine>>[];
  for (final l in usable) {
    final last = groups.isEmpty ? null : groups.last;
    if (last != null) {
      final cy =
          last.map((x) => x.centerY).reduce((a, b) => a + b) / last.length;
      if ((l.centerY - cy).abs() <= tolerance) {
        last.add(l);
        continue;
      }
    }
    groups.add([l]);
  }
  return [for (final g in groups) _Row(g)];
}

/// Nutrient row patterns, most specific first.
final _fieldPatterns = <(LabelField, RegExp)>[
  (LabelField.addedSugars, RegExp(r'added\s*sugar', caseSensitive: false)),
  (LabelField.sugars, RegExp(r'sugar', caseSensitive: false)),
  (LabelField.saturatedFat, RegExp(r'satur|\bSFA\b', caseSensitive: false)),
  (
    LabelField.transFat,
    RegExp(r'trans\b|trans\s*fat|\bTFA\b', caseSensitive: false),
  ),
  (LabelField.fibre, RegExp(r'fib(re|er)', caseSensitive: false)),
  (LabelField.carbohydrates, RegExp(r'carbo', caseSensitive: false)),
  (LabelField.protein, RegExp(r'prote', caseSensitive: false)),
  (LabelField.energy, RegExp(r'energy|calori', caseSensitive: false)),
  (LabelField.saltOrSodium, RegExp(r'sodium|\bsalt\b', caseSensitive: false)),
  (LabelField.fat, RegExp(r'\bfat\b|\bfats\b|lipid', caseSensitive: false)),
];

/// Rows that look like nutrients but aren't ones we read.
final _ignoreRow = RegExp(
  r'unsat|mono|poly|MUFA|PUFA|cholest|vitamin|calcium|iron|potassium',
  caseSensitive: false,
);

final _per100 = RegExp(r'100\s*(g|gm|ml)\b', caseSensitive: false);
final _perServe = RegExp(
  r'\b(per\s*)?(serv(e|ing|ings)?|portion|pack|piece|biscuit)s?\b',
  caseSensitive: false,
);
final _servingSize = RegExp(
  r'(?:serv(?:e|ing)?\s*size|serv(?:e|ing)|portion)'
  r'[^0-9]{0,20}?(?<size>\d+(?:\.\d+)?)\s*(?<unit>g|gm|ml)\b',
  caseSensitive: false,
);
final _number = RegExp(r'(<\s*)?(\d+(?:\.\d+)?)(\s*%)?');

class _Candidate {
  _Candidate(this.value, this.confidence);
  final double value;
  double confidence;
}

/// Reads a nutrition table. Returns null when no nutrient row was found.
LabelExtraction? parseNutritionLabel(
  List<OcrLine> lines, {
  ValueSource extractor = ValueSource.ocrLocal,
}) {
  final rows = _rows(lines);
  if (rows.isEmpty) return null;

  // 1. Classify rows.
  final nutrientRows = <(int, LabelField, int)>[]; // row index, field, end
  for (var i = 0; i < rows.length; i++) {
    final t = rows[i].text;
    if (_ignoreRow.hasMatch(t)) continue;
    for (final (field, re) in _fieldPatterns) {
      final m = re.firstMatch(t);
      if (m != null) {
        nutrientRows.add((i, field, m.end));
        break;
      }
    }
  }
  if (nutrientRows.isEmpty) return null;

  // 2. Column headers: the closest header row above the first nutrient.
  final firstNutrient = nutrientRows.first.$1;
  (double, double)? per100X;
  (double, double)? servingX;
  var per = Basis.per100g;
  var headerFound = false;
  for (var i = firstNutrient - 1; i >= 0 && !headerFound; i--) {
    final row = rows[i];
    final m100 = _per100.firstMatch(row.text);
    final mServe = _perServe.firstMatch(row.text);
    if (m100 != null) {
      per100X = row.spanOf(m100.start, m100.end);
      per = m100.group(1)!.toLowerCase() == 'ml'
          ? Basis.per100ml
          : Basis.per100g;
      headerFound = true;
    }
    if (mServe != null && (m100 == null || mServe.start != m100.start)) {
      servingX = row.spanOf(mServe.start, mServe.end);
      headerFound = true;
    }
  }
  if (per100X == null && servingX != null) per = Basis.perServing;

  // 3. Serving size, anywhere on the label.
  double? servingSize;
  var servingUnit = per == Basis.per100ml ? 'ml' : 'g';
  for (final row in rows) {
    final m = _servingSize.firstMatch(row.text);
    if (m != null) {
      servingSize = double.tryParse(m.namedGroup('size')!);
      final unit = m.namedGroup('unit')!.toLowerCase();
      servingUnit = unit == 'ml' ? 'ml' : 'g';
      break;
    }
  }

  // 4. Values.
  final found = <LabelField, _Candidate>{};
  _Candidate? kcal;
  _Candidate? kj;
  _Candidate? sodiumMg;
  _Candidate? saltG;

  for (final (rowIndex, field, labelEnd) in nutrientRows) {
    final row = rows[rowIndex];
    final text = row.text;
    final lower = text.toLowerCase();

    final numbers = <(double, double, bool, bool)>[]; // value, x, fixed, <
    for (final m in _number.allMatches(text, labelEnd)) {
      if (m.group(3) != null) continue; // %RDA
      final v = double.tryParse(m.group(2)!);
      if (v == null) continue;
      numbers.add((
        v,
        row.xAt(m.start, m.end),
        row.fixedIn(m.start, m.end),
        m.group(1) != null,
      ));
    }
    if (numbers.isEmpty) continue;

    // Pick the column.
    (double, double, bool, bool) chosen;
    double confidence;
    final p100 = per100X;
    final pServe = servingX;
    if (p100 != null) {
      chosen = _nearest(numbers, p100);
      if (pServe != null &&
          _distance(chosen.$2, pServe) < _distance(chosen.$2, p100)) {
        continue; // Only a per-serving value in this row.
      }
      confidence = ParseConfidence.column;
    } else if (pServe != null) {
      chosen = _nearest(numbers, pServe);
      confidence = ParseConfidence.servingColumn;
    } else {
      chosen = numbers.first;
      confidence = ParseConfidence.firstNumber;
    }
    var value = chosen.$1;
    if (chosen.$3) confidence -= ParseConfidence.fixedPenalty;
    if (chosen.$4) confidence = math.min(confidence, ParseConfidence.lessThan);

    switch (field) {
      case LabelField.energy:
        final hasKj = RegExp(r'\bkj\b').hasMatch(lower);
        final hasKcal = lower.contains('kcal') || lower.contains('calori');
        if (hasKj && hasKcal) {
          // "2008 kJ / 480 kcal": the number just before "kcal".
          final k = lower.indexOf('kcal');
          final kx = k < 0 ? double.infinity : row.xAt(k, k + 1);
          final before = numbers.where((n) => n.$2 <= kx).toList();
          if (before.isNotEmpty) value = before.last.$1;
          kcal ??= _plausible(value, confidence, max: 950);
        } else if (hasKj) {
          kj ??= _plausible(value, confidence, max: 3800);
        } else {
          // Indian labels give kcal; without a unit, assume it but check.
          kcal ??= _plausible(
            value,
            hasKcal ? confidence : math.min(confidence, 0.7),
            max: 950,
          );
        }
      case LabelField.saltOrSodium:
        if (lower.contains('sodium')) {
          final inGrams =
              !lower.contains('mg') && RegExp(r'\(\s*g\s*\)').hasMatch(lower);
          sodiumMg ??= inGrams
              ? _plausible(value * 1000, math.min(confidence, 0.8), max: 40000)
              : _plausible(value, confidence, max: 40000);
        } else {
          saltG ??= _plausible(value, confidence, max: 100);
        }
      default:
        found.putIfAbsent(field, () => _plausible(value, confidence, max: 100));
    }
  }

  var energyUnit = EnergyUnit.kcal;
  if (kcal != null) {
    found[LabelField.energy] = kcal;
  } else if (kj != null) {
    found[LabelField.energy] = kj;
    energyUnit = EnergyUnit.kJ;
  }
  var saltMode = SaltMode.sodiumMg;
  if (sodiumMg != null) {
    found[LabelField.saltOrSodium] = sodiumMg;
  } else if (saltG != null) {
    found[LabelField.saltOrSodium] = saltG;
    saltMode = SaltMode.saltG;
  }

  if (found.isEmpty) return null;

  // 5. Energy cross-check lowers confidence on a mismatch.
  final energy = found[LabelField.energy]?.value;
  final energyKcal = energy == null
      ? null
      : (energyUnit == EnergyUnit.kcal ? energy : energy / 4.184);
  final p = found[LabelField.protein]?.value;
  final c = found[LabelField.carbohydrates]?.value;
  final f = found[LabelField.fat]?.value;
  if (energyKcal != null && p != null && c != null && f != null) {
    final calculated = 4 * p + 4 * c + 9 * f;
    final tolerance = math.max(energyKcal * 0.15, 20.0);
    if ((energyKcal - calculated).abs() > tolerance) {
      for (final field in [
        LabelField.energy,
        LabelField.protein,
        LabelField.carbohydrates,
        LabelField.fat,
      ]) {
        final cand = found[field]!;
        cand.confidence = math.min(cand.confidence, 0.6);
      }
    }
  }

  return LabelExtraction(
    extractor: extractor,
    per: per,
    servingSize: servingSize,
    servingUnit: servingUnit,
    energyUnit: energyUnit,
    saltMode: saltMode,
    values: {
      for (final e in found.entries)
        e.key: ExtractedValue(
          e.value.value,
          confidence: double.parse(
            e.value.confidence.clamp(0, 1).toStringAsFixed(2),
          ),
        ),
    },
  );
}

/// 0 inside the span, else the distance to its nearest edge.
double _distance(double x, (double, double) span) {
  final (lo, hi) = span;
  if (x < lo) return lo - x;
  if (x > hi) return x - hi;
  return 0;
}

(double, double, bool, bool) _nearest(
  List<(double, double, bool, bool)> numbers,
  (double, double) span,
) => numbers.reduce(
  (a, b) => _distance(a.$2, span) <= _distance(b.$2, span) ? a : b,
);

_Candidate _plausible(double value, double confidence, {required double max}) =>
    _Candidate(
      value,
      value > max
          ? math.min(confidence, ParseConfidence.implausible)
          : confidence,
    );
