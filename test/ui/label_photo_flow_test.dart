import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/label_entry.dart';
import 'package:food_scanner/acquisition/label_parser.dart';
import 'package:food_scanner/acquisition/label_scanner.dart';
import 'package:food_scanner/acquisition/ocr_text.dart';
import 'package:food_scanner/acquisition/product_source.dart';
import 'package:food_scanner/data/memory_product_repository.dart';
import 'package:food_scanner/ui/app.dart';
import 'package:material_ui/material_ui.dart';

import '../acquisition/label_parser_test.dart' as fixtures;
import 'ui_test_helpers.dart';

Future<MemoryProductRepository> openNotFound(
  WidgetTester tester,
  FakeLabelScanner scanner,
) async {
  useTallScreen(tester);
  final repo = MemoryProductRepository();
  await tester.pumpWidget(
    FoodScannerApp(
      services: testServices(
        repository: repo,
        source: StubSource(const LookupNotFound()),
        labelScanner: scanner,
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
  return repo;
}

String fieldText(WidgetTester tester, LabelField f) =>
    tester.widget<TextField>(find.byKey(Key('field_${f.id}'))).controller!.text;

void main() {
  final lines = fixtures.table(fixtures.biscuit);

  testWidgets('photo → values pre-filled → confirm → graded', (tester) async {
    final scanner = FakeLabelScanner(
      LabelScanResult(lines: lines, extraction: parseNutritionLabel(lines)),
    );
    final repo = await openNotFound(tester, scanner);

    expect(find.text('Take a photo of the label'), findsOneWidget);
    await tester.tap(find.byKey(const Key('labelFromCamera')));
    await tester.pumpAndSettle();
    expect(scanner.lastSource, PhotoSource.camera);

    expect(find.text('Check the label'), findsOneWidget);
    expect(fieldText(tester, LabelField.energy), '454');
    expect(fieldText(tester, LabelField.saltOrSodium), '352');
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('servingSize')))
          .controller!
          .text,
      '25',
    );
    expect(
      find.text('What the reader saw (${lines.length} lines)'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('name')), 'Glucose biscuits');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm and save'));
    await tester.pumpAndSettle();

    expect(find.text('Result'), findsOneWidget);
    expect(find.text('Glucose biscuits'), findsOneWidget);
    expect(find.text('Grade E'), findsOneWidget);
    expect(find.textContaining('Read from label photo ·'), findsOneWidget);
    expect(repo.corrections, isEmpty); // nothing needed correcting
  });

  testWidgets('no table found: says so and opens the empty form', (
    tester,
  ) async {
    final scanner = FakeLabelScanner(
      const LabelScanResult(
        lines: [
          OcrLine(
            'Best before 6 months',
            left: 0,
            top: 0,
            right: 300,
            bottom: 30,
          ),
        ],
      ),
    );
    await openNotFound(tester, scanner);
    await tester.tap(find.byKey(const Key('labelFromGallery')));
    await tester.pumpAndSettle();

    expect(scanner.lastSource, PhotoSource.gallery);
    expect(
      find.textContaining('Couldn\'t find a nutrition table'),
      findsOneWidget,
    );
    expect(find.text('Enter the label'), findsOneWidget);
    expect(find.text('What the reader saw (1 lines)'), findsOneWidget);
  });

  testWidgets('cancelling the camera changes nothing', (tester) async {
    final scanner = FakeLabelScanner(
      const LabelScanResult(lines: []),
      cancel: true,
    );
    await openNotFound(tester, scanner);
    await tester.tap(find.byKey(const Key('labelFromCamera')));
    await tester.pumpAndSettle();
    expect(
      find.text('This product isn\'t in Open Food Facts yet'),
      findsOneWidget,
    );
  });

  testWidgets('typing is still an option', (tester) async {
    await openNotFound(
      tester,
      FakeLabelScanner(const LabelScanResult(lines: [])),
    );
    await tester.tap(find.byKey(const Key('labelTyped')));
    await tester.pumpAndSettle();
    expect(find.text('Enter the label'), findsOneWidget);
  });
}
