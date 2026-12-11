import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/label_entry.dart';
import 'package:food_scanner/acquisition/off_contributor.dart';
import 'package:food_scanner/acquisition/product_source.dart';
import 'package:food_scanner/data/memory_product_repository.dart';
import 'package:food_scanner/data/product_repository.dart';
import 'package:food_scanner/ui/result_screen.dart';
import 'package:food_scanner/ui/services.dart';
import 'package:material_ui/material_ui.dart';

import '../compare/compare_test.dart'
    show FakeSearch, digestive, marie, oats, obs;
import 'ui_test_helpers.dart';

Future<void> openResult(
  WidgetTester tester,
  AppServices services,
  SavedProduct product,
) async {
  useTallScreen(tester);
  await tester.pumpWidget(
    Services(
      services: services,
      child: MaterialApp(home: ResultScreen(product: product)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('compare with a product from history', (tester) async {
    final repo = MemoryProductRepository();
    final marieBiscuit = await repo.saveObservation(
      obs('8900000000001', 'Marie', marie),
    );
    await repo.recordScan(marieBiscuit);
    final oatsProduct = await repo.saveObservation(
      obs('8900000000003', 'Oats', oats, tags: const ['en:cereals']),
    );
    await repo.recordScan(oatsProduct);

    await openResult(tester, testServices(repository: repo), marieBiscuit);
    // Downloaded from Open Food Facts: nothing to share.
    expect(find.byKey(const Key('shareToOff')), findsNothing);

    await tester.tap(find.byKey(const Key('compareAction')));
    await tester.pumpAndSettle();
    expect(find.text('Compare Marie with…'), findsOneWidget);
    await tester.tap(find.byKey(Key('pick_${oatsProduct.productId}')));
    await tester.pumpAndSettle();

    expect(find.text('Oats has the better grade.'), findsOneWidget);
    expect(
      find.text(
        'Oats has less calories, sugars, saturated fat and salt, and more '
        'fibre and protein.',
      ),
      findsOneWidget,
    );
    expect(find.text('Per 100 g'), findsOneWidget);
    expect(find.text('6 mg'), findsOneWidget); // oats sodium
  });

  testWidgets('find better options, compare and open one', (tester) async {
    final repo = MemoryProductRepository();
    final marieBiscuit = await repo.saveObservation(
      obs('8900000000001', 'Marie', marie),
    );
    final search = FakeSearch(
      SearchFound([
        obs('8900000000004', 'Oat biscuit', oats),
        obs('8900000000006', 'Digestive', digestive),
      ], total: 40),
    );
    await openResult(
      tester,
      testServices(repository: repo, search: search),
      marieBiscuit,
    );

    await tester.tap(find.byKey(const Key('findAlternatives')));
    await tester.pumpAndSettle();
    expect(search.lastTag, 'en:biscuits');
    expect(find.text('Oat biscuit'), findsOneWidget);
    expect(find.text('Digestive'), findsOneWidget);
    expect(find.textContaining('among 2 "Biscuits" products'), findsOneWidget);

    await tester.tap(find.byKey(const Key('compare_8900000000004')));
    await tester.pumpAndSettle();
    expect(find.text('Oat biscuit has the better grade.'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oat biscuit'));
    await tester.pumpAndSettle();
    expect(find.text('Grade A'), findsOneWidget);
  });

  testWidgets('no better options: says how many were checked', (tester) async {
    final repo = MemoryProductRepository();
    final oatsProduct = await repo.saveObservation(
      obs('8900000000003', 'Oats', oats),
    );
    await openResult(
      tester,
      testServices(
        repository: repo,
        search: FakeSearch(
          SearchFound([obs('8900000000001', 'Marie', marie)], total: 1),
        ),
      ),
      oatsProduct,
    );
    await tester.tap(find.byKey(const Key('findAlternatives')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'None of the 1 "Biscuits" products (your scans and Open Food Facts, '
        'India) has a better grade.',
      ),
      findsOneWidget,
    );
  });

  group('share with Open Food Facts', () {
    Future<SavedProduct> userLabel(MemoryProductRepository repo) =>
        repo.saveObservation(
          confirmLabel(
            const LabelDraft(
              productName: 'Local biscuits',
              barcode: '8901234567890',
              values: {LabelField.sugars: 25, LabelField.protein: 7},
            ),
            now: DateTime.utc(2026, 12, 10, 12),
          ).observation,
        );

    testWidgets('needs consent and an account; sends the label', (
      tester,
    ) async {
      final repo = MemoryProductRepository();
      final contributor = FakeContributor();
      await openResult(
        tester,
        testServices(repository: repo, contributor: contributor),
        await userLabel(repo),
      );

      await tester.tap(find.byKey(const Key('shareToOff')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('testServerBanner')), findsOneWidget);
      expect(find.textContaining('nutriment_sugars: 25'), findsOneWidget);
      FilledButton send() =>
          tester.widget(find.byKey(const Key('sendContribution')));
      expect(send().onPressed, isNull);

      await tester.enterText(find.byKey(const Key('offUser')), 'nid');
      await tester.enterText(find.byKey(const Key('offPassword')), 'secret');
      await tester.pumpAndSettle();
      expect(send().onPressed, isNull); // no consent yet

      await tester.tap(find.byKey(const Key('offConsent')));
      await tester.pumpAndSettle();
      expect(send().onPressed, isNotNull);

      await tester.tap(find.byKey(const Key('sendContribution')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('contributionDone')), findsOneWidget);
      expect(contributor.lastCredentials!.userId, 'nid');
      expect(contributor.lastObservation!.barcode, '8901234567890');
    });

    testWidgets('shows why it failed', (tester) async {
      final repo = MemoryProductRepository();
      await openResult(
        tester,
        testServices(
          repository: repo,
          contributor: FakeContributor(
            const ContributionFailed(
              'Open Food Facts didn\'t accept that username and password.',
            ),
          ),
        ),
        await userLabel(repo),
      );
      await tester.tap(find.byKey(const Key('shareToOff')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('offUser')), 'nid');
      await tester.enterText(find.byKey(const Key('offPassword')), 'bad');
      await tester.tap(find.byKey(const Key('offConsent')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sendContribution')));
      await tester.pumpAndSettle();
      expect(
        find.text('Open Food Facts didn\'t accept that username and password.'),
        findsOneWidget,
      );
    });
  });
}
