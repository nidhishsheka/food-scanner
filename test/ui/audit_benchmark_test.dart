import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/label_parser.dart';
import 'package:food_scanner/acquisition/label_scanner.dart';
import 'package:food_scanner/acquisition/observation.dart';
import 'package:food_scanner/acquisition/product_source.dart';
import 'package:food_scanner/data/benchmark_store.dart';
import 'package:food_scanner/data/memory_product_repository.dart';
import 'package:food_scanner/ui/about_screen.dart';
import 'package:food_scanner/ui/app.dart';
import 'package:food_scanner/ui/result_screen.dart';
import 'package:food_scanner/ui/services.dart';
import 'package:material_ui/material_ui.dart';

import '../acquisition/label_parser_test.dart' as fixtures;
import 'ui_test_helpers.dart';

Observation withClaims(List<String> claims) {
  final b = biscuitObservation(
    ingredients: 'Wheat flour, sugar, palm oil, milk solids',
  );
  return Observation(
    source: b.source,
    observedAt: b.observedAt,
    barcode: b.barcode,
    productName: b.productName,
    brand: b.brand,
    categoriesTags: b.categoriesTags,
    basis: b.basis,
    ingredientsText: b.ingredientsText,
    claims: claims,
    nutrients: b.nutrients,
  );
}

Future<void> showResult(
  WidgetTester tester,
  Observation o, {
  BenchmarkStore? benchmark,
}) async {
  useTallScreen(tester);
  final repo = MemoryProductRepository();
  final product = await repo.saveObservation(o);
  await tester.pumpWidget(
    Services(
      services: testServices(repository: repo, benchmark: benchmark),
      child: MaterialApp(home: ResultScreen(product: product)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('label check: claims that don\'t hold up are flagged', (
    tester,
  ) async {
    await showResult(tester, withClaims(['high_protein', 'no_added_sugar']));
    expect(find.text('Label check'), findsOneWidget);
    expect(
      find.text('"High protein" doesn\'t meet the FSSAI level'),
      findsOneWidget,
    );
    expect(
      find.text('"No added sugar", but the ingredients list sugar'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('auditClean')), findsNothing);
  });

  testWidgets('label check: a consistent label says so', (tester) async {
    await showResult(tester, biscuitObservation());
    expect(find.byKey(const Key('auditClean')), findsOneWidget);
    expect(find.text('The label adds up'), findsOneWidget);
  });

  testWidgets('benchmark mode: a checked label is recorded with the reading', (
    tester,
  ) async {
    useTallScreen(tester);
    final lines = fixtures.table(fixtures.biscuit);
    final store = MemoryBenchmarkStore()..on = true;
    await tester.pumpWidget(
      FoodScannerApp(
        services: testServices(
          repository: MemoryProductRepository(),
          source: StubSource(const LookupNotFound()),
          labelScanner: FakeLabelScanner(
            LabelScanResult(
              lines: lines,
              extraction: parseNutritionLabel(lines),
            ),
          ),
          benchmark: store,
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
    await tester.tap(find.byKey(const Key('labelFromCamera')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name')), 'Glucose biscuits');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm and save'));
    await tester.pumpAndSettle();

    final r = store.records.single;
    expect(r.barcode, '8901234567890');
    expect(r.truth['energy_kcal'], 454);
    expect(r.labelLines.length, lines.length);
    expect(r.photos['nutrition'], endsWith('_nutrition.jpg'));
    // And the result offers the benchmark photo for scanned products.
    expect(find.byKey(const Key('benchmarkCapture')), findsOneWidget);
  });

  testWidgets('about: switch benchmark mode on, see the count', (tester) async {
    useTallScreen(tester);
    final store = MemoryBenchmarkStore();
    await tester.pumpWidget(
      Services(
        services: testServices(benchmark: store),
        child: const MaterialApp(home: AboutScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0 products recorded on this phone'), findsOneWidget);
    await tester.tap(find.byKey(const Key('benchmarkMode')));
    await tester.pumpAndSettle();
    expect(store.on, isTrue);
  });
}
