// The only information the AI is given about a product: what the app
// already computed and shows. Pure Dart.

import 'dart:convert';

import '../ingredients/analysis.dart';
import '../insights/insights.dart';
import '../nutrition/explain.dart' show formatNumber;
import '../nutrition/grading.dart';
import '../nutrition/nutrient.dart';
import '../nutrition/nutrition_facts.dart';
import '../nutrition/validation.dart';

const _shownNutrients = [
  Nutrient.energyKcal,
  Nutrient.protein,
  Nutrient.carbohydrates,
  Nutrient.sugars,
  Nutrient.addedSugars,
  Nutrient.fat,
  Nutrient.saturatedFat,
  Nutrient.transFat,
  Nutrient.fibre,
  Nutrient.salt,
  Nutrient.sodium,
];

String _value(Nutrient n, double v) => switch (n) {
  Nutrient.energyKcal => '${v.round()} kcal',
  Nutrient.sodium => '${v.round()} mg',
  _ => '${formatNumber(v)} g',
};

/// Builds the facts sheet. Values that failed validation are left out.
Map<String, Object?> buildFactsSheet({
  required String productName,
  String? brand,
  required NutritionFacts facts,
  required GradeResult grade,
  required List<Insight> insights,
  IngredientAnalysis? ingredients,
  String? ingredientsText,
}) {
  final invalid = invalidNutrients(grade.issues);
  final b = grade.breakdown;
  List<Map<String, String>> group(InsightKind k) => [
    for (final i in insights)
      if (i.kind == k)
        {'title': i.title, 'detail': i.detail, 'reference': i.reference},
  ];
  final text = ingredientsText?.trim();

  return {
    'product': productName,
    'brand': ?brand,
    'values_are': facts.isLiquid ? 'per 100 ml' : 'per 100 g',
    'grade': {
      'status': switch (grade.status) {
        GradeStatus.graded => 'graded',
        GradeStatus.range => 'grade range, because data is missing',
        GradeStatus.insufficientData => 'not enough data to grade',
        GradeStatus.notApplicable => 'not graded (category not covered)',
      },
      'grade': ?grade.gradeLabel,
      'score_out_of_100': ?grade.score100Label,
      'nutri_score_points': ?grade.score,
      'scored_as': grade.category.category.label,
      'algorithm':
          'Nutri-Score 2023 (A best, E worst); the score out of 100 is the '
          'same points on a 0-100 scale (A 80-100, B 60-79, C 40-59, '
          'D 20-39, E 0-19)',
    },
    'data_confidence': grade.confidence.name,
    if (grade.missing.isNotEmpty)
      'missing_values': [for (final m in grade.missing) m.label],
    if (b != null)
      'grade_breakdown': [
        for (final c in b.components)
          if (c.points > 0 && c.value != null)
            {
              'component': c.id.label,
              'value': formatNumber(c.value!),
              'unit': c.id.unit,
              'points': c.points,
              'max_points': c.maxPoints,
              'effect': c.negative ? 'against' : 'in favour',
              if (!c.counted) 'counted': false,
            },
      ],
    if (grade.notes.isNotEmpty) 'notes': grade.notes,
    'what_to_watch': group(InsightKind.watch),
    'whats_good': group(InsightKind.good),
    'worth_knowing': group(InsightKind.info),
    'nutrition': {
      for (final n in _shownNutrients)
        if (facts[n] != null && !invalid.contains(n))
          n == Nutrient.energyKcal ? 'Energy' : n.label: _value(n, facts[n]!),
    },
    if (facts.servingSize != null)
      'serving_size':
          '${formatNumber(facts.servingSize!)} ${facts.servingUnit ?? 'g'}',
    if (ingredients != null) ...{
      'allergens': [for (final a in ingredients.allergens) a.label],
      'may_contain': [for (final a in ingredients.traces) a.label],
      'additives': [
        for (final a in ingredients.additives)
          [
            a.additive?.name ?? 'Unknown additive',
            a.ins,
            ?a.function,
          ].join(', '),
      ],
      if (ingredients.sugarNames.isNotEmpty)
        'sugar_ingredients': ingredients.sugarNames,
    },
    if (text != null && text.isNotEmpty)
      'ingredients_text': text.length > 800
          ? '${text.substring(0, 800)}…'
          : text,
  };
}

String factsJson(Map<String, Object?> sheet) =>
    const JsonEncoder.withIndent(' ').convert(sheet);
