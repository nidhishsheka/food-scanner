import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/label_entry.dart';
import 'package:food_scanner/acquisition/product_source.dart';
import 'package:food_scanner/data/memory_product_repository.dart';
import 'package:food_scanner/nutrition/nutrient.dart';
import 'package:food_scanner/ui/app.dart';
import 'package:food_scanner/ui/label_entry_screen.dart';
import 'package:food_scanner/ui/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_helpers.dart';

Finder field(LabelField f) => find.byKey(Key('field_${f.id}'));

Future<void> enterBiscuitLabel(WidgetTester tester) async {
  await tester.enterText(find.byKey(const Key('name')), 'Local biscuits');
  const values = {
    LabelField.energy: '480',
    LabelField.protein: '7',
    LabelField.carbohydrates: '70',
    LabelField.sugars: '25',
    LabelField.fat: '19',
    LabelField.saturatedFat: '9',
    LabelField.fibre: '2',
    LabelField.saltOrSodium: '350',
  };
  for (final e in values.entries) {
    await tester.enterText(field(e.key), e.value);
  }
  await tester.pumpAndSettle();
}

FilledButton saveButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byKey(const Key('save')));

void main() {
  testWidgets('not found → enter the label → graded result → saved', (
    tester,
  ) async {
    useTallScreen(tester);
    final repo = MemoryProductRepository();
    await tester.pumpWidget(
      FoodScannerApp(
        services: testServices(
          repository: repo,
          source: StubSource(const LookupNotFound()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('barcodeField')),
      '8901234567890',
    );
    await tester.tap(find.text('Look up'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('enterLabel')));
    await tester.pumpAndSettle();

    expect(find.text('Enter the label'), findsOneWidget);
    expect(find.text('Barcode 8901234567890'), findsOneWidget);

    await enterBiscuitLabel(tester);
    // Live preview before saving.
    expect(find.text('Grade E'), findsOneWidget);

    await tester.tap(find.byKey(const Key('save')));
    await tester.pumpAndSettle();

    // Result screen
    expect(find.text('Result'), findsOneWidget);
    expect(find.text('Local biscuits'), findsOneWidget);
    expect(find.text('Grade E'), findsOneWidget);
    expect(find.textContaining('Entered by you ·'), findsOneWidget);

    // Back home: in history; scanning again shows the saved label directly.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Local biscuits'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('barcodeField')),
      '8901234567890',
    );
    await tester.tap(find.text('Look up'));
    await tester.pumpAndSettle();
    expect(find.text('Result'), findsOneWidget);
    expect(find.text('Local biscuits'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_off_outlined), findsNothing);
  });

  testWidgets('save is blocked until the label makes sense', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(
      Services(
        services: testServices(),
        child: const MaterialApp(home: LabelEntryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(saveButton(tester).onPressed, isNull);
    expect(find.text('Enter the product name.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('name')), 'Chips');
    await tester.enterText(field(LabelField.sugars), '2');
    await tester.pumpAndSettle();
    expect(saveButton(tester).onPressed, isNotNull);

    await tester.enterText(field(LabelField.fat), 'abc');
    await tester.pumpAndSettle();
    expect(find.text('Not a number'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);

    await tester.enterText(field(LabelField.fat), '30');
    await tester.tap(find.text('per serving'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter the serving size, since the values are per serving.'),
      findsOneWidget,
    );
    expect(saveButton(tester).onPressed, isNull);

    await tester.enterText(find.byKey(const Key('servingSize')), '30');
    await tester.pumpAndSettle();
    expect(saveButton(tester).onPressed, isNotNull);
  });

  testWidgets('checking an extraction highlights doubtful values and keeps '
      'corrections', (tester) async {
    useTallScreen(tester);
    final repo = MemoryProductRepository();
    const extraction = LabelExtraction(
      extractor: ValueSource.ocrLocal,
      productName: 'Cream biscuits',
      values: {
        LabelField.energy: ExtractedValue(480, confidence: 0.95),
        LabelField.protein: ExtractedValue(7, confidence: 0.9),
        LabelField.sugars: ExtractedValue(52, confidence: 0.4),
        LabelField.saturatedFat: ExtractedValue(9, confidence: 0.9),
        LabelField.saltOrSodium: ExtractedValue(350, confidence: 0.85),
      },
    );
    await tester.pumpWidget(
      Services(
        services: testServices(repository: repo),
        child: const MaterialApp(
          home: LabelEntryScreen(
            barcode: '8901234567890',
            extraction: extraction,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Check the label'), findsOneWidget);
    expect(find.text('Check this value against the pack'), findsOneWidget);

    await tester.enterText(field(LabelField.sugars), '25');
    await tester.pumpAndSettle();
    expect(find.text('Check this value against the pack'), findsNothing);

    await tester.tap(find.text('Confirm and save'));
    await tester.pumpAndSettle();

    expect(find.text('Cream biscuits'), findsOneWidget);
    final saved = repo.corrections.values.single;
    expect(saved.single.field, 'sugars');
    expect(saved.single.extracted, '52 g');
    expect(saved.single.corrected, '25 g');
    expect(saved.single.confidence, 0.4);
  });

  testWidgets('home offers label entry for products without a barcode', (
    tester,
  ) async {
    await tester.pumpWidget(FoodScannerApp(services: testServices()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('enterLabelByHand')));
    await tester.pumpAndSettle();
    expect(find.text('Enter the label'), findsOneWidget);
    expect(find.textContaining('Barcode'), findsNothing);
  });
}
