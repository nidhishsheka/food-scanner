import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/off_client.dart';
import 'package:food_scanner/ui/app.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_helpers.dart';

void main() {
  final found = File(
    'test/fixtures/off_v2_product_found.json',
  ).readAsStringSync();
  final notFound = File(
    'test/fixtures/off_v2_product_not_found.json',
  ).readAsStringSync();

  OffClient client(String body, int status, {List<Uri>? log}) => OffClient(
    client: MockClient((request) async {
      log?.add(request.url);
      return http.Response(
        body,
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );

  testWidgets('typing a barcode opens the result, then history shows it', (
    tester,
  ) async {
    useTallScreen(tester);
    final requests = <Uri>[];
    await tester.pumpWidget(
      FoodScannerApp(
        services: testServices(source: client(found, 200, log: requests)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('barcodeField')),
      '8901234567890',
    );
    await tester.tap(find.text('Look up'));
    await tester.pumpAndSettle();

    // Request went to the v2 API with a field list.
    expect(requests.single.path, '/api/v2/product/8901234567890.json');
    expect(requests.single.queryParameters['fields'], contains('nutriments'));

    // Result screen
    expect(find.text('Result'), findsOneWidget);
    expect(find.text('Some product'), findsOneWidget);
    expect(find.textContaining('Open Food Facts ·'), findsOneWidget);
    // This fixture declares more sugar than carbohydrate, so it can't be
    // graded exactly and the inconsistency is shown.
    expect(
      find.text('Sugars are higher than total carbohydrate.'),
      findsOneWidget,
    );

    // Change the category: the choice is applied immediately.
    await tester.tap(find.byKey(const Key('changeCategory')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beverage'));
    await tester.pumpAndSettle();
    expect(find.text('Scored as: Beverage'), findsOneWidget);
    expect(find.text('Chosen by you'), findsOneWidget);

    // Back home: it's in the history.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Some product'), findsOneWidget);
  });

  testWidgets('unknown product shows the not-found screen', (tester) async {
    await tester.pumpWidget(
      FoodScannerApp(services: testServices(source: client(notFound, 404))),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('barcodeField')),
      '8901234567890',
    );
    await tester.tap(find.text('Look up'));
    await tester.pumpAndSettle();

    expect(
      find.text('This product isn\'t in Open Food Facts yet'),
      findsOneWidget,
    );
  });

  testWidgets('an invalid barcode is caught before any request', (
    tester,
  ) async {
    final requests = <Uri>[];
    await tester.pumpWidget(
      FoodScannerApp(
        services: testServices(source: client(found, 200, log: requests)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('barcodeField')), '12345');
    await tester.tap(find.text('Look up'));
    await tester.pumpAndSettle();

    expect(find.textContaining('doesn\'t look valid'), findsOneWidget);
    expect(requests, isEmpty);
  });
}
