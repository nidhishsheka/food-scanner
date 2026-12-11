// Food additives by E / INS number. Pure Dart.
//
// Indian labels use INS numbers ("INS 503(ii)", or just "503(ii)" after a
// class name). INS and E numbers are the same codes; the E list is the EU
// subset. Data: Open Food Facts taxonomies (ODbL), generated into
// additive_data.g.dart by scripts/generate_additives.py.

part 'additive_data.g.dart';

/// EFSA's finding on whether some people may exceed the acceptable daily
/// intake (ADI) at high consumption.
enum OverexposureRisk { none, moderate, high, unknown }

class Additive {
  const Additive({
    required this.code,
    required this.display,
    required this.name,
    this.classes = const [],
    this.overexposureRisk = OverexposureRisk.unknown,
    this.efsaUrl,
    this.nonNutritiveSweetener = false,
  });

  /// Normalised code, e.g. `e503ii`.
  final String code;

  /// E-number as printed in the EU, e.g. `E503(ii)`.
  final String display;

  /// English name, e.g. "Ammonium hydrogen carbonate".
  final String name;

  /// Functional classes, e.g. `en:emulsifier`.
  final List<String> classes;
  final OverexposureRisk overexposureRisk;

  /// EFSA scientific opinion, when there is one.
  final String? efsaUrl;
  final bool nonNutritiveSweetener;

  /// "INS 503(ii)", as on Indian labels.
  String get ins => 'INS ${display.substring(1)}';

  /// Human-readable classes, e.g. ["Emulsifier"].
  List<String> get classNames => [for (final c in classes) _classNames[c] ?? c];
}

final _codePattern = RegExp(
  r'^(?:ins|e)?\s*-?\s*(\d{3,4})\s*([a-z])?\s*(?:\(?\s*(i{1,3}|iv|v|vi{1,3}|ix|x)\s*\)?)?$',
  caseSensitive: false,
);

/// "INS 503(ii)", "E503ii", "503 (ii)", "e-322" → `e503ii`, `e322`.
/// Returns null for anything that isn't an additive code.
String? normalizeAdditiveCode(String raw) {
  final m = _codePattern.firstMatch(raw.trim());
  if (m == null) return null;
  final number = m.group(1)!;
  final letter = (m.group(2) ?? '').toLowerCase();
  final roman = (m.group(3) ?? '').toLowerCase();
  return 'e$number$letter$roman';
}

/// Looks up an additive. Falls back to the base code ("e322i" → "e322")
/// when the sub-type isn't in the data.
Additive? lookupAdditive(String rawOrCode) {
  final code = rawOrCode.startsWith('en:')
      ? rawOrCode.substring(3).toLowerCase()
      : normalizeAdditiveCode(rawOrCode);
  if (code == null) return null;
  final exact = _additives[code];
  if (exact != null) return exact;
  final base = RegExp(r'^e\d+').firstMatch(code)?.group(0);
  return base == null ? null : _additives[base];
}

/// Number of additives in the data set.
int get additiveCount => _additives.length;
