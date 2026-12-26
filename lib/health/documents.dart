import '../nutrition/nutrient.dart';
import 'plan.dart';

/// Parse only entire, affirmative English instructions with explicit units.
/// No inferred duration, inequality, conversion, or lab-derived prescription.
Rule? parseInstruction(String line) {
  final match = RegExp(
    r'^(?:(limit|target|max|maximum) )?([a-z ]+?) (to |at most |up to |<= |≤ )?(\d+(?:\.\d+)?) *(mg|g|kcal|kj) *(?:/ *|per |a )?(day|daily|snack)\.?$',
  ).firstMatch(line.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' '));
  if (match == null || match[1] == null && match[3] == null) return null;
  final key = switch (match[2]) {
    'carbs' || 'carbohydrates' => 'carbohydrate',
    'added sugar' => 'added sugars',
    'fiber' => 'fibre',
    'calories' => 'energy',
    _ => match[2],
  };
  final n = Nutrient.values
      .where(
        (n) => n.label.toLowerCase() == key && n.unit.toLowerCase() == match[5],
      )
      .firstOrNull;
  final number = double.parse(match[4]!);
  if (n == null || number <= 0 || !number.isFinite) return null;
  final target = match[1] == 'target';
  if (target && (match[6] == 'snack' || match[3] != null)) return null;
  return Rule(
    n,
    target
        ? Scope.target
        : match[6] == 'snack'
        ? Scope.snack
        : Scope.daily,
    number,
  );
}

final _lab = RegExp(
  r'^(HbA1c|FBS|fasting (?:blood )?glucose|postprandial glucose|LDL(?:-C)?|HDL(?:-C)?|triglycerides|total cholesterol|creatinine|eGFR|urea|ALT|AST|GGT|vitamin (?:D|B12)|ferritin|ha?emoglobin|MCV|sodium|potassium|calcium|uric acid|TSH)\s*:?\s*(\d+(?:\.\d+)?)\s*(%|[a-zµμ]+(?:/[a-z0-9.µμ²]+)*)\s*(.*)$',
  caseSensitive: false,
);
String? labReading(String line) {
  final m = _lab.firstMatch(line.trim());
  if (m == null) return null;
  return '${m[1]} · ${m[2]} ${m[3]} · ${m[4]!.isEmpty ? "range unavailable" : m[4]}';
}

bool validDate(String s) {
  final d = DateTime.tryParse(s);
  return d != null && s == dayKey(d) && !d.isAfter(DateTime.now());
}
