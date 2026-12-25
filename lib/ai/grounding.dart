// A deterministic check on AI answers: every number in the answer must
// appear in the facts it was given. Pure Dart.

final _number = RegExp(r'\d+(?:[.,]\d+)?');

List<double> numbersIn(String text) => [
  for (final m in _number.allMatches(text))
    ?double.tryParse(m.group(0)!.replaceAll(',', '.')),
];

/// Numbers in [answer] that don't match any number in [facts], allowing
/// for rounding. Counting words like "1 serving" (1–3) are ignored.
List<double> ungroundedNumbers(String answer, String facts) {
  final known = numbersIn(facts);
  bool matches(double a) {
    if (a >= 1 && a <= 3 && a == a.roundToDouble()) return true;
    for (final f in known) {
      if ((a - f).abs() <= 0.051) return true;
      if (a == f.roundToDouble()) return true;
      if (f != 0 && (a - f).abs() / f.abs() <= 0.01) return true;
    }
    return false;
  }

  return [
    for (final a in numbersIn(answer))
      if (!matches(a)) a,
  ];
}
