import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/data/memory_product_repository.dart';
import 'package:food_scanner/ui/result_screen.dart';
import 'package:food_scanner/ui/services.dart';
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
    expect(find.text('Salt *'), findsOneWidget);
    expect(find.text('0.88 g'), findsOneWidget);
    expect(find.text('25 g'), findsOneWidget); // sugars per 100 g
    expect(find.text('7.5 g'), findsOneWidget); // sugars per serving

    // Sources
    expect(find.textContaining('Entered by you · 5 Dec 2026'), findsOneWidget);
    expect(find.textContaining('not an official Nutri-Score'), findsOneWidget);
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
