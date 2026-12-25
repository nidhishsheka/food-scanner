import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/label_scanner.dart';
import 'package:food_scanner/acquisition/observation.dart';
import 'package:food_scanner/acquisition/ocr_text.dart';
import 'package:food_scanner/data/memory_product_repository.dart';
import 'package:food_scanner/nutrition/nutrient.dart';
import 'package:food_scanner/nutrition/nutrition_facts.dart';
import 'package:food_scanner/ui/label_entry_screen.dart';
import 'package:food_scanner/ui/result_screen.dart';
import 'package:food_scanner/ui/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_helpers.dart';

Observation offProduct({
  List<String> tags = const ['en:biscuits'],
  String name = 'Test biscuits',
}) => Observation(
  source: ValueSource.off,
  observedAt: DateTime.utc(2026, 12, 5, 12),
  barcode: '8901234567890',
  productName: name,
  brand: 'Test Brand',
  categoriesTags: tags,
  basis: Basis.per100g,
  nutrients: [
    RawNutrient(
      nutrient: Nutrient.sugars,
      value: 25,
      unit: 'g',
      per: Basis.per100g,
      source: ValueSource.off,
    ),
  ],
);

Future<void> showResult(WidgetTester tester, Observation o) async {
  useTallScreen(tester);
  final repo = MemoryProductRepository();
  final product = await repo.saveObservation(o);
  await tester.pumpWidget(
    Services(
      services: testServices(repository: repo),
      child: MaterialApp(home: ResultScreen(product: product)),
    ),
  );
  await tester.pumpAndSettle();
}

String text(WidgetTester tester, String key) =>
    tester.widget<TextField>(find.byKey(Key(key))).controller!.text;

void main() {
  testWidgets('the grade comes with a score out of 100', (tester) async {
    await showResult(tester, biscuitObservation());
    expect(find.text('16/100'), findsOneWidget);
    expect(find.text('Grade E'), findsOneWidget);
  });

  testWidgets('missing values: add them from the pack, name pre-filled', (
    tester,
  ) async {
    await showResult(tester, offProduct());
    expect(find.text('Not enough data'), findsOneWidget);
    await tester.tap(find.byKey(const Key('addMissing')));
    await tester.pumpAndSettle();
    expect(find.byType(LabelEntryScreen), findsOneWidget);
    expect(text(tester, 'name'), 'Test biscuits');
    expect(text(tester, 'brand'), 'Test Brand');
  });

  testWidgets('chewing gum is not graded, and not asked for values', (
    tester,
  ) async {
    await showResult(
      tester,
      offProduct(
        name: 'Happydent',
        tags: const ['en:snacks', 'en:confectioneries', 'en:chewing-gums'],
      ),
    );
    expect(find.text('Not graded'), findsOneWidget);
    expect(find.byKey(const Key('addMissing')), findsNothing);
  });

  testWidgets('name and brand from a photo of the front', (tester) async {
    useTallScreen(tester);
    OcrLine l(String t, double top, double h) => OcrLine(
      t,
      left: 10,
      top: top,
      right: 10 + t.length * h,
      bottom: top + h,
    );
    final scanner = FakeLabelScanner(
      LabelScanResult(
        lines: [
          l('HAPPYDENT', 40, 60),
          l('WHITE', 140, 30),
          l('Net Wt. 15.4 g', 300, 12),
        ],
      ),
    );
    await tester.pumpWidget(
      Services(
        services: testServices(labelScanner: scanner),
        child: const MaterialApp(home: LabelEntryScreen(barcode: '89000816')),
      ),
    );
    await tester.tap(find.byKey(const Key('namePhoto')));
    await tester.pumpAndSettle();

    // Biggest text goes in as the name straight away…
    expect(text(tester, 'name'), 'Happydent');
    // …and the user can say which is which.
    await tester.tap(find.byKey(const Key('useName_1')));
    await tester.tap(find.byKey(const Key('useBrand_0')));
    await tester.tap(find.byKey(const Key('namePickerDone')));
    await tester.pumpAndSettle();
    expect(text(tester, 'name'), 'White');
    expect(text(tester, 'brand'), 'Happydent');
  });

  testWidgets('category: "work it out" shows the guess from the name', (
    tester,
  ) async {
    useTallScreen(tester);
    await tester.pumpWidget(
      Services(
        services: testServices(),
        child: const MaterialApp(home: LabelEntryScreen()),
      ),
    );
    await tester.enterText(find.byKey(const Key('name')), 'Mango juice');
    await tester.pumpAndSettle();
    expect(find.textContaining('Looks like: beverage'), findsOneWidget);
  });
}
