import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/data/memory_product_repository.dart';
import 'package:food_scanner/ui/result_screen.dart';
import 'package:food_scanner/ui/services.dart';
import 'package:food_scanner/ui/widgets/result_sections.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_helpers.dart';

void main() {
  testWidgets('shows grade, reasons, India flags, table and sources', (
    tester,
  ) async {
    useTallScreen(tester);
    final repo = MemoryProductRepository();
    final product = await repo.saveObservation(biscuitObservation());

    await tester.pumpWidget(
      Services(
        services: testServices(repository: repo),
        child: MaterialApp(home: ResultScreen(product: product)),
      ),
    );
    await tester.pumpAndSettle();

    // Header and grade
    expect(find.text('Cream biscuits'), findsOneWidget);
    expect(find.text('Test Brand'), findsOneWidget);
    expect(find.text('Grade E'), findsOneWidget);
    expect(find.text('Nutri-Score 2023 algorithm · 24 points'), findsOneWidget);
    expect(find.text('Data confidence: High'), findsOneWidget);
    expect(find.text('Scored as: General food'), findsOneWidget);

    // Why this grade
    expect(
      find.textContaining('Saturated fat 9 g: 8 of 10 points'),
      findsOneWidget,
    );
    expect(find.textContaining('Protein (7 g) isn\'t counted'), findsOneWidget);

    // India flags
    expect(find.text('High salt'), findsOneWidget);
    expect(find.text('High added sugar'), findsOneWidget);
    expect(find.text('High energy'), findsOneWidget);

    // Nutrition table: per 100 g and per 30 g serving, salt is calculated
    expect(find.text('Per serving (30 g)'), findsOneWidget);
    Finder inTable(String text) => find.descendant(
      of: find.byType(NutritionTable),
      matching: find.text(text),
    );
    expect(inTable('Salt *'), findsOneWidget);
    expect(inTable('0.88 g'), findsOneWidget);
    expect(inTable('25 g'), findsOneWidget); // sugars per 100 g
    expect(inTable('7.5 g'), findsOneWidget); // sugars per serving

    // Sources
    expect(find.textContaining('Entered by you · 5 Dec 2026'), findsOneWidget);
    expect(find.textContaining('not an official Nutri-Score'), findsOneWidget);
  });

  testWidgets('insights, portions and ingredients', (tester) async {
    useTallScreen(tester);
    final repo = MemoryProductRepository();
    final product = await repo.saveObservation(
      biscuitObservation(
        ingredients:
            'Ingredients: Wheat Flour (Atta) (68%), Sugar, Edible Vegetable '
            'Oil (Palm), Invert Sugar Syrup, Milk Solids (1%), Raising Agents '
            '[503(ii), 500(ii)], Iodised Salt, Emulsifiers [Soya Lecithin '
            '(322(i)), 471]. Contains Wheat, Milk, Soy. May contain traces '
            'of Nuts.',
        packSize: 60,
      ),
    );
    await tester.pumpWidget(
      Services(
        services: testServices(repository: repo),
        child: MaterialApp(home: ResultScreen(product: product)),
      ),
    );
    await tester.pumpAndSettle();

    // At a glance
    expect(find.text('What to watch'), findsOneWidget);
    expect(find.text('What\'s good'), findsOneWidget);
    expect(find.text('Worth knowing'), findsOneWidget);
    expect(find.byKey(const Key('insight_india_highSalt')), findsOneWidget);
    expect(find.text('Source of protein'), findsOneWidget);
    expect(find.text('This 60 g pack counts as 2 servings'), findsOneWidget);

    // Portions: 1 serving (30 g) by default, then the whole pack, then 45 g.
    expect(find.text('144 kcal · 7%'), findsOneWidget);
    await tester.tap(find.byKey(const Key('portion_pack')));
    await tester.pumpAndSettle();
    expect(find.text('288 kcal · 14%'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('portion_custom')), '45');
    await tester.pumpAndSettle();
    expect(find.text('216 kcal · 11%'), findsOneWidget);

    // Ingredients
    expect(find.text('Contains'), findsOneWidget);
    expect(find.widgetWithText(Chip, 'Milk'), findsOneWidget);
    expect(find.text('May contain'), findsOneWidget);
    expect(find.widgetWithText(Chip, 'Tree nuts'), findsOneWidget);
    expect(find.text('Sugars listed: Sugar, Invert sugar'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('additive_e503ii')),
        matching: find.text('INS 503(ii) · Raising Agents'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the score is stored once the result is shown', (tester) async {
    final repo = MemoryProductRepository();
    final product = await repo.saveObservation(biscuitObservation());
    await repo.recordScan(product);

    await tester.pumpWidget(
      Services(
        services: testServices(repository: repo),
        child: MaterialApp(home: ResultScreen(product: product)),
      ),
    );
    await tester.pumpAndSettle();

    final history = await repo.history();
    expect(history.single.gradeLabel, 'E');
  });
}
