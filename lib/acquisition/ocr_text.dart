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
