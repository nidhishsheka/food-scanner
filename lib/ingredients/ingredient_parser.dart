// Parses an ingredient list into a tree. Pure Dart.
//
//   "Wheat flour (maida) (52%), Sugar, Raising agents [503(ii), 500(ii)],
//    Emulsifiers (322(i), 471). Contains wheat and milk."

import 'additives.dart';

class Ingredient {
  const Ingredient({
    required this.text,
    required this.name,
    this.percent,
    this.children = const [],
    this.additiveCodes = const [],
  });

  /// As written.
  final String text;

  /// Without percentages and bracketed parts, e.g. "Wheat flour".
  final String name;
  final double? percent;
  final List<Ingredient> children;

  /// Normalised additive codes found in this ingredient itself
  /// (not its children), e.g. `e503ii`.
  final List<String> additiveCodes;

  /// This ingredient and all nested ones.
  Iterable<Ingredient> get all sync* {
    yield this;
    for (final c in children) {
      yield* c.all;
    }
  }

  @override
  String toString() =>
      children.isEmpty ? name : '$name(${children.join(', ')})';
}

/// Words that introduce additives on Indian labels.
final additiveClassWords = RegExp(
  r'emulsif|stabili[sz]|thicken|raising|leaven|acidity|acidulant|preserv|'
  r'antioxid|colou?r|flavou?r enhancer|humectant|sweetener|firming|'
  r'anti-?caking|glazing|gelling|bulking|improver|conditioner|'
  r'class\s*i{1,2}\b',
  caseSensitive: false,
);

final _percent = RegExp(r'(\d+(?:[.,]\d+)?)\s*%');
final _insCode = RegExp(
  r'\b(?:INS|E)\s*-?\s*(\d{3,4}[a-z]?(?:\s*\(\s*(?:i{1,3}|iv|v|vi{1,3}|ix|x)\s*\))?)',
  caseSensitive: false,
);

/// Cuts "Ingredients:" off the front and allergen statements off the end.
/// Returns (ingredient list, trailing statements).
(String, String) splitStatements(String text) {
  var t = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  t = t.replaceFirst(
    RegExp(r'^\s*ingredients?\s*[:\-–]?\s*', caseSensitive: false),
    '',
  );
  final m = RegExp(
    r'(\.\s*|\s)(allergen\s*(information|advice|declaration)?\s*[:\-]|contains\s*[:\-]?\s|may\s+contain|manufactured\s+in\s+a\s+facility|processed\s+in)',
    caseSensitive: false,
  ).firstMatch(t);
  if (m == null) return (t.replaceFirst(RegExp(r'[.\s]+$'), ''), '');
  return (
    t.substring(0, m.start).replaceFirst(RegExp(r'[.\s]+$'), ''),
    t.substring(m.start).trim(),
  );
}

/// Parses an ingredient list. Never throws; unparseable text gives a
/// single ingredient.
List<Ingredient> parseIngredients(String text) {
  final (list, _) = splitStatements(text);
  return _parseList(list);
}

List<Ingredient> _parseList(String s) => [
  for (final part in _splitTopLevel(s))
    if (part.trim().isNotEmpty) _parseOne(part.trim()),
];

/// Splits on commas and semicolons that aren't inside brackets.
List<String> _splitTopLevel(String s) {
  final out = <String>[];
  var depth = 0;
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (c == '(' || c == '[' || c == '{') depth++;
    if (c == ')' || c == ']' || c == '}') depth = depth > 0 ? depth - 1 : 0;
    // A comma between digits is a decimal separator ("2,5%").
    final decimalComma =
        c == ',' &&
        i > 0 &&
        i + 1 < s.length &&
        RegExp(r'\d').hasMatch(s[i - 1]) &&
        RegExp(r'\d').hasMatch(s[i + 1]);
    if ((c == ',' || c == ';') && depth == 0 && !decimalComma) {
      out.add(buf.toString());
      buf.clear();
    } else {
      buf.write(c);
    }
  }
  out.add(buf.toString());
  return out;
}

Ingredient _parseOne(String text) {
  // Separate the outer text from top-level bracket groups.
  final outer = StringBuffer();
  final groups = <String>[];
  var depth = 0;
  final group = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    final open = c == '(' || c == '[' || c == '{';
    final close = c == ')' || c == ']' || c == '}';
    if (open) {
      if (depth > 0) group.write(c);
      depth++;
    } else if (close) {
      depth = depth > 0 ? depth - 1 : 0;
      if (depth == 0) {
        groups.add(group.toString());
        group.clear();
      } else {
        group.write(c);
      }
    } else if (depth > 0) {
      group.write(c);
    } else {
      outer.write(c);
    }
  }
  if (group.isNotEmpty) groups.add(group.toString()); // unclosed bracket

  double? percent;
  final outerText = outer.toString();
  final pm = _percent.firstMatch(outerText);
  if (pm != null) {
    percent = double.tryParse(pm.group(1)!.replaceAll(',', '.'));
  }

  final isClass = additiveClassWords.hasMatch(outerText);
  final codes = <String>{
    for (final m in _insCode.allMatches(outerText))
      ?normalizeAdditiveCode(m.group(1)!),
  };

  final children = <Ingredient>[];
  for (final g in groups) {
    final gt = g.trim();
    // "(52%)" — just a percentage.
    final onlyPercent = RegExp(r'^(\d+(?:[.,]\d+)?)\s*%$').firstMatch(gt);
    if (onlyPercent != null) {
      percent ??= double.tryParse(onlyPercent.group(1)!.replaceAll(',', '.'));
      continue;
    }
    // "(INS 322)", "(322(i), 471)" after a class word, or a lone code.
    // "508 & 412", "501(i) and 500(i)": split codes joined by & / and.
    final parts = [
      for (final p in _splitTopLevel(gt))
        ...p.split(RegExp(r'\s*(?:&|\band\b)\s*')).map((x) => x.trim()),
    ]..removeWhere((p) => p.isEmpty);
    String? codeOf(String p) {
      final prefixed = RegExp(
        r'^(ins|e)\s*-?\s*',
        caseSensitive: false,
      ).hasMatch(p);
      final code = normalizeAdditiveCode(p);
      // Bare numbers count only after a class word, or alone in brackets.
      return code != null && (prefixed || isClass || parts.length == 1)
          ? code
          : null;
    }

    final allCodes = parts.isNotEmpty && parts.every((p) => codeOf(p) != null);
    if (allCodes) {
      for (final p in parts) {
        codes.add(codeOf(p)!);
      }
      continue;
    }
    // Otherwise nested ingredients ("Soya Lecithin (322(i))", "maida").
    final nested = _parseList(gt);
    if (isClass) {
      // Bare numbers listed among named additives: "[Soya lecithin, 471]".
      for (final n in nested) {
        final code = normalizeAdditiveCode(n.text);
        if (code != null) {
          codes.add(code);
        } else {
          children.add(n);
        }
      }
    } else {
      children.addAll(nested);
    }
  }

  // Section headings: "Masala Tastemaker: Mixed spices" → "Mixed spices".
  final afterHeading = outerText.contains(':')
      ? outerText.substring(outerText.lastIndexOf(':') + 1)
      : outerText;
  final name = afterHeading
      .replaceAll(_percent, '')
      .replaceAll(_insCode, '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[\s.:\-–]+|[\s.:\-–]+$'), '')
      .trim();

  return Ingredient(
    text: text,
    name: name.isEmpty ? text.trim() : name,
    percent: percent,
    children: children,
    additiveCodes: codes.toList(),
  );
}
