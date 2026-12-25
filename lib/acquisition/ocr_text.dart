// Text recognised in a photo, independent of the OCR engine. Pure Dart.

/// One line of recognised text and where it is in the image (pixels).
class OcrLine {
  const OcrLine(
    this.text, {
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  factory OcrLine.fromJson(Map<String, dynamic> j) => OcrLine(
    j['text'] as String,
    left: (j['l'] as num).toDouble(),
    top: (j['t'] as num).toDouble(),
    right: (j['r'] as num).toDouble(),
    bottom: (j['b'] as num).toDouble(),
  );

  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;

  double get centerY => (top + bottom) / 2;
  double get height => bottom - top;

  Map<String, Object> toJson() => {
    'text': text,
    'l': left.round(),
    't': top.round(),
    'r': right.round(),
    'b': bottom.round(),
  };

  @override
  String toString() => text;
}

/// Lines in reading order (top to bottom, left to right within a row),
/// joined with spaces.
String readingOrder(List<OcrLine> lines) {
  final sorted = [...lines]
    ..sort((a, b) {
      final dy = a.centerY - b.centerY;
      final h = (a.height + b.height) / 4;
      return dy.abs() > h ? dy.sign.toInt() : a.left.compareTo(b.left);
    });
  return sorted.map((l) => l.text.trim()).where((t) => t.isNotEmpty).join(' ');
}

/// The ingredient list from a photo of the back of a pack: the text from
/// the word "Ingredients" on, or everything if the word isn't found.
String ingredientsFromLines(List<OcrLine> lines) {
  final text = readingOrder(lines);
  final m = RegExp(
    r'ingredients?\s*[:\-]?',
    caseSensitive: false,
  ).firstMatch(text);
  final from = m == null ? text : text.substring(m.end);
  return from.trim();
}

final _noise = RegExp(
  r'\b(net\s*(wt|weight|qty|quantity)|mrp|m\.r\.p|rs\.?|inr|incl|taxes|'
  r'best\s*before|use\s*by|mfd|mfg|exp|batch|lot\s*no|fssai|lic|'
  r'licen[cs]e|ingredients?|nutrition(al)?\s*(information|facts)|www|'
  r'https?|customer\s*care|toll\s*free|e-?mail|manufactured|marketed|'
  r'packed\s*by|address)\b',
  caseSensitive: false,
);

/// Nutrition-table rows ("Protein 6.2 g"), not names like "Protein Bar".
final _nutrientRow = RegExp(
  r'\b(kcal|kj|protein|carbohydrates?|sugars?|fat|sodium|serving)\b.*\d|'
  r'\d.*\b(kcal|kj|protein|carbohydrates?|sugars?|fat|sodium|serving)\b',
  caseSensitive: false,
);

final _quantity = RegExp(
  r'^\s*[\d.,]+\s*(g|gm|gms|kg|ml|l|ltr|mg|%)?\s*$',
  caseSensitive: false,
);

/// Turns "HAPPYDENT WHITE" into "Happydent White" and "PARLE-G" into
/// "Parle-G"; leaves mixed-case text alone.
String tidyCase(String s) {
  final t = s.trim().replaceAll(RegExp(r'\s+'), ' ');
  final letters = t.replaceAll(RegExp(r'[^A-Za-z]'), '');
  if (letters.length < 2 || letters != letters.toUpperCase()) return t;
  return t.replaceAllMapped(
    RegExp(r'[A-Z]{2,}'),
    (m) => '${m[0]![0]}${m[0]!.substring(1).toLowerCase()}',
  );
}

/// Candidate names from a photo of the front of a pack, biggest text first.
///
/// Product names and brands are usually the largest text on the front, so
/// lines are ranked by height. Lines that sit directly under each other in
/// a similar size ("Dark" / "Fantasy") are joined. Prices, weights, licence
/// numbers and nutrition words are dropped. The user picks which is the
/// name and which is the brand; nothing is filled in without being shown.
List<String> frontOfPackCandidates(List<OcrLine> lines, {int max = 8}) {
  final usable = [
    for (final l in lines)
      if (l.text.trim().replaceAll(RegExp(r'[^A-Za-z]'), '').length >= 2 &&
          !_quantity.hasMatch(l.text) &&
          !_noise.hasMatch(l.text) &&
          !_nutrientRow.hasMatch(l.text) &&
          l.height > 0)
        l,
  ]..sort((a, b) => a.top.compareTo(b.top));

  // Join stacked lines of similar size.
  final groups = <({String text, double height})>[];
  OcrLine? prev;
  for (final l in usable) {
    final p = prev;
    final stacked =
        p != null &&
        (l.height - p.height).abs() <= 0.25 * p.height &&
        l.top - p.bottom <= 0.6 * p.height &&
        l.left < p.right &&
        l.right > p.left;
    if (stacked && groups.isNotEmpty) {
      final g = groups.removeLast();
      groups.add((text: '${g.text} ${l.text.trim()}', height: g.height));
    } else {
      groups.add((text: l.text.trim(), height: l.height));
    }
    prev = l;
  }

  groups.sort((a, b) => b.height.compareTo(a.height));
  final seen = <String>{};
  return [
    for (final g in groups)
      if (seen.add(tidyCase(g.text).toLowerCase())) tidyCase(g.text),
  ].take(max).toList();
}
