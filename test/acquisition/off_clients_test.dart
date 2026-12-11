// HTTP behaviour of the Open Food Facts clients, with a mocked network.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/label_entry.dart';
import 'package:food_scanner/acquisition/off_client.dart';
import 'package:food_scanner/acquisition/off_contributor.dart';
import 'package:food_scanner/acquisition/product_source.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final product =
      (jsonDecode(
                File(
                  'test/fixtures/off_v2_product_found.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>)['product']
          as Map<String, dynamic>;

  group('category search', () {
    test('asks for the best-graded products in India', () async {
      late Uri asked;
      final client = OffClient(
        client: MockClient((r) async {
          asked = r.url;
          return http.Response(
            jsonEncode({
              'count': 512,
              'products': [product, product],
            }),
            200,
          );
        }),
      );
      final r = await client.searchCategory('en:biscuits');
      expect(asked.path, '/api/v2/search');
      expect(asked.queryParameters['categories_tags'], 'en:biscuits');
      expect(asked.queryParameters['countries_tags'], 'en:india');
      expect(asked.queryParameters['sort_by'], 'nutriscore_score');
      expect(r, isA<SearchFound>());
      final found = r as SearchFound;
      expect(found.total, 512);
      expect(found.products, hasLength(2));
      expect(found.products.first.productName, 'Some product');
    });

    test('offline', () async {
      final client = OffClient(
        client: MockClient((r) async => throw http.ClientException('down')),
      );
      final r = await client.searchCategory('en:biscuits');
      expect(r, isA<SearchFailed>());
      expect((r as SearchFailed).offline, isTrue);
    });
  });

  group('contribution', () {
    final label = confirmLabel(
      const LabelDraft(
        productName: 'Local biscuits',
        barcode: '8901234567890',
        values: {LabelField.sugars: 25},
      ),
      now: DateTime.utc(2026, 12, 5),
    ).observation;

    test(
      'debug builds post to the test server with the user account',
      () async {
        late http.Request sent;
        final c = OffContributor.forBuild(
          release: false,
          appVersion: '0.5.0',
          client: MockClient((r) async {
            sent = r;
            return http.Response(
              jsonEncode({'status': 1, 'status_verbose': 'fields saved'}),
              200,
            );
          }),
        );
        expect(c.isTestServer, isTrue);
        final r = await c.contribute(label, const OffCredentials('nid', 'pw'));
        expect(r, isA<ContributionSaved>());
        expect(
          sent.url.toString(),
          'https://world.openfoodfacts.net/cgi/product_jqm2.pl',
        );
        expect(sent.method, 'POST');
        expect(sent.bodyFields['user_id'], 'nid');
        expect(sent.bodyFields['nutriment_sugars'], '25');
        expect(sent.headers['Authorization'], startsWith('Basic '));
      },
    );

    test('release builds post to the real database', () {
      final c = OffContributor.forBuild(release: true, appVersion: '1');
      expect(c.isTestServer, isFalse);
      expect(c.baseUrl, 'https://world.openfoodfacts.org');
    });

    test('wrong account is explained', () async {
      final c = OffContributor.forBuild(
        release: false,
        appVersion: '1',
        client: MockClient(
          (r) async => http.Response(
            jsonEncode({'status': 0, 'status_verbose': 'no user credentials'}),
            200,
          ),
        ),
      );
      final r = await c.contribute(label, const OffCredentials('nid', 'bad'));
      expect(
        (r as ContributionFailed).message,
        contains('didn\'t accept that username'),
      );
    });
  });
}
