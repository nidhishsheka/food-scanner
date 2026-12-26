import 'dart:convert';
import 'package:food_scanner/acquisition/observation.dart';
import 'package:food_scanner/nutrition/nutrition_facts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/health/documents.dart';
import 'package:food_scanner/health/plan.dart';
import 'package:food_scanner/app/personal_fit.dart';
import 'package:food_scanner/audit/context.dart';
import 'package:food_scanner/audit/claims.dart';
import 'package:food_scanner/audit/label_audit.dart';
import 'package:food_scanner/ingredients/analysis.dart';
import 'package:food_scanner/nutrition/nutrient.dart';
import 'package:food_scanner/data/product_repository.dart';
import 'nutrition/test_helpers.dart';
import 'ui/ui_test_helpers.dart';

void main() {
  const sugar = Nutrient.addedSugars,
      fat = Nutrient.saturatedFat,
      carb = Nutrient.carbohydrates,
      sodium = Nutrient.sodium;
  final today = DateTime(2026, 10, 3, 10);
  final per = {sugar: 24.0, fat: 12.0, carb: 68.0, sodium: 420.0};
  Plan sample() => Plan()
    ..rules.addAll(const [
      Rule(sugar, Scope.daily, 20),
      Rule(fat, Scope.daily, 15),
      Rule(sodium, Scope.daily, 1800),
      Rule(carb, Scope.snack, 20),
      Rule(Nutrient.fibre, Scope.target, 30),
    ])
    ..meals.add(Meal(today, 'Breakfast', {sugar: 14, fat: 12, sodium: 1200}));
  Fit fit(Plan p, {bool complete = true, double margin = 0}) => evaluate(
    p,
    per,
    25,
    today,
    complete: complete,
    snack: true,
    margin: margin,
  );
  test('a linked result is contextual and can be removed independently', () {
    final p = sample()..labs.add('test reading');
    p.contextByRule[p.rules.first.id] = p.labs.single;
    expect(fit(p).ceiling, 25);
    p.removeLab(p.labs.first);
    expect(p.contextByRule, isEmpty);
    expect(fit(p).ceiling, 25);
  });
  test('25 g ceiling has two binding constraints', () {
    final r = fit(sample());
    expect(r.ceiling, 25);
    expect(r.limiting, [sugar, fat]);
    expect(r.pressure, 1);
    expect(r.rows.last.portion, isNull);
  });
  test(
    'diary is never presumed complete',
    () => expect(fit(sample(), complete: false).ceiling, isNull),
  );
  test('missing nutrient on product or in a meal blocks the ceiling', () {
    expect(
      evaluate(sample(), {sugar: 23}, 1, today, complete: true).ceiling,
      isNull,
    );
    expect(fit(sample()..meals.add(Meal(today, 'Other', {}))).ceiling, isNull);
  });
  test('older diary entries do not affect current day', () {
    expect(
      fit(
        sample()..meals.add(Meal(DateTime(2026, 10, 2), 'Other', {})),
      ).ceiling,
      25,
    );
  });
  test('snacks accumulate', () {
    final p = sample()
      ..meals.add(
        Meal(today, 'Snack', {
          sugar: 0,
          fat: 0,
          carb: 19,
          sodium: 0,
        }, snack: true),
      );
    expect(fit(p).ceiling, closeTo(100 / 68, 1e-6));
  });
  test('larger uncertainty cannot increase the bound', () {
    for (int i = 1; i <= 50; i++) {
      expect(
        fit(sample(), margin: i / 100).ceiling,
        lessThan(fit(sample(), margin: (i - 1) / 100).ceiling!),
      );
    }
  });
  test('zero, exhausted and negative values', () {
    final p = Plan()..rules.add(const Rule(sugar, Scope.daily, 2));
    expect(evaluate(p, {sugar: 0}, 1, today, complete: true).ceiling, isNull);
    expect(
      evaluate(p, {sugar: -1}, 1, today, complete: true).blockers,
      isNotEmpty,
    );
    p.meals.add(Meal(today, 'x', {sugar: 2}));
    expect(fit(p).ceiling, 0);
  });
  test('limits and goals cannot contradict', () {
    expect(sample().conflict(const Rule(sugar, Scope.target, 22)), isNotNull);
    expect(sample().conflict(const Rule(sugar, Scope.daily, 10)), isNotNull);
  });
  test('lab results never become rules', () {
    expect(labReading('HbA1c 6.3 % 4–6'), contains('4–6'));
    expect(parseInstruction('HbA1c 6.3 % 4–6'), isNull);
    expect(validDate('2025-02-30'), false);
    expect(labReading('Patient name: Test'), isNull);
  });
  test('instruction grammar rejects ambiguous and negated lines', () {
    expect(parseInstruction('Limit sodium to 1800 mg/day')?.amount, 1800);
    expect(parseInstruction('Target fibre 30 g/day')?.scope, Scope.target);
    expect(parseInstruction('Max carbs 20 g/snack')?.scope, Scope.snack);
    for (final line in [
      'Do not limit sodium to 1800 mg/day',
      'Sodium 1800 mg/day',
      'Max sodium 2 g/day',
      'Max sodium 200 mg/day if ill',
      'Target fibre 0 g/day',
    ]) {
      expect(parseInstruction(line), isNull);
    }
  });
  test('round trip retains health and diary details', () {
    final p = sample()
      ..labs.add('lab')
      ..avoid = 'grapefruit'
      ..allergies.add('milk');
    final restored = Plan.read(
      jsonDecode(jsonEncode(p)) as Map<String, dynamic>,
    );
    expect(jsonEncode(restored), jsonEncode(p));
    expect(fit(restored).ceiling, 25);
  });
  test('allergy traces prevent a recommendation', () {
    final p = sample()..allergies.add('peanuts');
    final item = SavedProduct(
      productId: 1,
      observationId: 1,
      observation: biscuitObservation(
        ingredients: 'Flour, sugar. May contain peanuts.',
      ),
    );
    final f = CheckedFood(item, p);
    expect(f.warnings.join(), contains('Peanuts'));
    expect(
      evaluate(
        p,
        f.values,
        10,
        today,
        complete: true,
        warnings: f.warnings,
      ).ceiling,
      isNull,
    );
  });
  test('distinct sugar claims and ambiguous sweetener', () {
    expect(claimsFromText('No refined sugar added'), [Claim.refined]);
    final report = auditLabel(
      facts: facts({}),
      ingredients: analyzeIngredients('Oats, maltodextrin'),
      claims: [Claim.noAddedSugar],
    );
    expect(report.items.single.kind, AuditKind.cantCheck);
  });
  test('whole wheat evidence quotes percentages', () {
    final report = auditLabel(
      facts: facts({}),
      ingredients: analyzeIngredients('Maida (52%), whole wheat flour (12%)'),
      claims: [Claim.whole],
    );
    expect(report.items.single.detail, contains('52%'));
    expect(report.items.single.detail, contains('12%'));
  });
  test('sweetener mass only summed with percentages', () {
    String check(String text) => packagingContext(
      analyzeIngredients(text),
      facts({}),
      null,
      null,
    ).join();
    expect(
      check('Sugar (18%), glucose syrup (15%), invert sugar syrup (12%)'),
      contains('45%'),
    );
    expect(check('Sugar (18%), glucose syrup'), isNot(contains('by declared')));
  });

  test(
    'local ranking respects category, units, source verification and lower required share',
    () {
      final p = Plan()..rules.add(const Rule(sodium, Scope.daily, 400));
      SavedProduct item(
        int id,
        double content, {
        String tag = 'en:biscuits',
        bool photo = false,
        Basis basis = Basis.per100g,
      }) => SavedProduct(
        productId: id,
        observationId: id,
        observation: Observation(
          source: ValueSource.manual,
          observedAt: today,
          basis: basis,
          categoriesTags: [tag],
          nutrients: [
            RawNutrient(
              nutrient: sodium,
              value: content,
              unit: 'mg',
              per: basis,
              source: photo ? ValueSource.ocrLocal : ValueSource.manual,
            ),
          ],
        ),
      );
      final base = CheckedFood(item(1, 300), p);
      final history = [
        for (final x in [
          item(2, 200),
          item(3, 40),
          item(4, 20, tag: 'en:drinks'),
          item(5, 1, photo: true),
          item(6, 5, basis: Basis.per100ml),
          item(7, 340),
        ])
          HistoryEntry(product: x, scannedAt: today),
      ];
      final options = swaps(
        base,
        p,
        history,
        (f) => evaluate(
          p,
          f.values,
          100,
          today,
          complete: true,
          warnings: f.warnings,
        ),
      );
      expect(options.map((x) => x.$1.product.productId), [3, 2]);
    },
  );
  test('unverified OCR does not supply a numeric claim verdict', () {
    final report = auditLabel(
      facts: facts(
        {Nutrient.sugars: 0},
        source: ValueSource.ocrLocal,
        verified: false,
      ),
      claims: [Claim.sugarFree],
    );
    expect(report.items.single.kind, AuditKind.cantCheck);
  });
}
