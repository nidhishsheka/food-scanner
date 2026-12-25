import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/ai/ai_settings.dart';
import 'package:food_scanner/ai/facts_sheet.dart';
import 'package:food_scanner/ai/grounding.dart';
import 'package:food_scanner/ai/prompts.dart';
import 'package:food_scanner/ingredients/analysis.dart';
import 'package:food_scanner/insights/insights.dart';
import 'package:food_scanner/nutrition/category.dart';
import 'package:food_scanner/nutrition/grading.dart';
import 'package:food_scanner/nutrition/nutrient.dart';

import '../ingredients/ingredients_test.dart' show glucoseBiscuit;
import '../nutrition/test_helpers.dart';

Map<String, Object?> biscuitSheet({Map<Nutrient, double> values = biscuit}) {
  final f = facts(values, servingSize: 30);
  final g = gradeProduct(
    f,
    const CategoryDecision(ScoringCategory.general, CategorySource.offTags),
  );
  final a = analyzeIngredients(glucoseBiscuit);
  return buildFactsSheet(
    productName: 'Cream biscuits',
    brand: 'Test Brand',
    facts: f,
    grade: g,
    insights: buildInsights(facts: f, grade: g, ingredients: a),
    ingredients: a,
    ingredientsText: glucoseBiscuit,
  );
}

void main() {
  group('facts sheet', () {
    test('holds exactly what the app shows', () {
      final s = biscuitSheet();
      final grade = s['grade']! as Map;
      expect(s['product'], 'Cream biscuits');
      expect(s['values_are'], 'per 100 g');
      expect(grade['grade'], 'E');
      expect(grade['nutri_score_points'], 24);
      expect(grade['scored_as'], 'General food');
      expect(s['data_confidence'], 'high');
      expect((s['nutrition']! as Map)['Energy'], '480 kcal');
      expect((s['nutrition']! as Map)['Salt'], '0.88 g');
      expect(s['serving_size'], '30 g');
      final watch = [
        for (final w in s['what_to_watch']! as List) (w as Map)['title'],
      ];
      expect(watch, contains('High in salt'));
      expect(s['allergens'], containsAll(<String>['Milk', 'Soy']));
      expect(
        (s['additives']! as List).first,
        startsWith('Ammonium hydrogen carbonate, INS 503(ii)'),
      );
      final breakdown = s['grade_breakdown']! as List;
      expect(
        breakdown.any(
          (c) => (c as Map)['component'] == 'Protein' && c['counted'] == false,
        ),
        isTrue,
      );
    });

    test('leaves out values that failed validation', () {
      final s = biscuitSheet(values: Map.of(biscuit)..[Nutrient.sugars] = 90);
      expect((s['nutrition']! as Map).containsKey('Sugars'), isFalse);
      expect(s['missing_values'], ['Sugars']);
    });
  });

  group('prompts', () {
    test('explain: system rules, facts, then the request', () {
      final m = explainMessages(biscuitSheet());
      expect(m.first.role, 'system');
      expect(m.first.content, contains('Use only the FACTS'));
      expect(m[1].content, startsWith('FACTS:'));
      expect(m[1].content, contains('"grade": "E"'));
      expect(m.last.role, 'user');
      expect(m.last.content, contains('under 100 words'));
    });

    test('questions carry the conversation so far', () {
      final m = questionMessages(biscuitSheet(), const [
        ('Is it high in salt?', 'Yes, 0.88 g per 100 g.'),
      ], 'What about sugar?');
      expect(m.map((x) => x.role).toList(), [
        'system',
        'user',
        'assistant',
        'user',
        'assistant',
        'user',
      ]);
      expect(m.last.content, startsWith('What about sugar?'));
      expect(m.last.toJson()['role'], 'user');
    });
  });

  group('grounding', () {
    final factsText = factsJson(biscuitSheet());

    test('numbers from the facts pass, allowing rounding', () {
      expect(
        ungroundedNumbers(
          'It gets an E with 24 points. Salt is 0.88 g per 100 g, about '
          '0.9 g, and it has 480 kcal. One serving is 30 g.',
          factsText,
        ),
        isEmpty,
      );
    });

    test('invented numbers are caught', () {
      expect(
        ungroundedNumbers('It has 12 g of fibre and 35% sugar.', factsText),
        [12, 35],
      );
    });

    test('numbersIn reads decimals with a comma', () {
      expect(numbersIn('0,88 g and 480 kcal'), [0.88, 480]);
    });
  });

  group('settings', () {
    test('off by default and needs a model (and a key, except locally)', () {
      const s = AiSettings();
      expect(s.enabled, isFalse);
      expect(s.isUsable, isFalse);
      final local = s.copyWith(enabled: true, model: 'llama3.2');
      expect(local.isUsable, isTrue); // Ollama needs no key
      expect(local.effectiveBaseUrl, 'http://localhost:11434/v1');
      final openai = local.copyWith(provider: AiProvider.openai);
      expect(openai.isUsable, isFalse);
      expect(openai.problem, 'Enter your API key.');
      expect(openai.copyWith(apiKey: 'sk-x').isUsable, isTrue);
    });

    test('custom address, trailing slash removed', () {
      const s = AiSettings(
        enabled: true,
        provider: AiProvider.custom,
        baseUrl: 'http://192.168.1.5:11434/v1/',
        model: 'm',
        apiKey: 'k',
      );
      expect(s.effectiveBaseUrl, 'http://192.168.1.5:11434/v1');
      expect(AiProvider.fromName('groq'), AiProvider.groq);
      expect(AiProvider.fromName('nope'), AiProvider.ollama);
    });
  });
}
