import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'off_parser.dart';
import 'product_source.dart';

/// True in browser builds, where the User-Agent header can't be set.
const _isWeb = bool.fromEnvironment('dart.library.js_interop');

/// Open Food Facts API v2 client. docs/ARCHITECTURE.md "Network".
class OffClient implements ProductSource {
  OffClient({
    http.Client? client,
    this.baseUrl = 'https://world.openfoodfacts.org',
    this.userAgent = 'FoodScanner/0.1 (open source; food_scanner app)',
    this.timeout = const Duration(seconds: 10),
    DateTime Function()? clock,
  }) : _client = client ?? http.Client(),
       _clock = clock ?? DateTime.now;

  final http.Client _client;
  final String baseUrl;
  final String userAgent;
  final Duration timeout;
  final DateTime Function() _clock;

  Uri productUri(String barcode) => Uri.parse(
    '$baseUrl/api/v2/product/$barcode.json',
  ).replace(queryParameters: {'fields': offFields.join(',')});

  @override
  Future<LookupResult> lookup(String barcode) async {
    final http.Response response;
    try {
      response = await _client
          .get(
            productUri(barcode),
            headers: {
              // Open Food Facts accepts X-User-Agent from browsers.
              if (_isWeb)
                'X-User-Agent': userAgent
              else
                'User-Agent': userAgent,
              'Accept': 'application/json',
            },
          )
          .timeout(timeout);
    } on TimeoutException {
      return const LookupFailed('Open Food Facts took too long to respond.');
    } on SocketException {
      return const LookupFailed('No internet connection.', offline: true);
    } on http.ClientException {
      return const LookupFailed('No internet connection.', offline: true);
    }

    // API v2 answers 404 with a JSON body for unknown products.
    if (response.statusCode != 200 && response.statusCode != 404) {
      return LookupFailed(
        'Open Food Facts returned an error (${response.statusCode}).',
      );
    }

    final Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      return const LookupFailed('Open Food Facts sent an unreadable answer.');
    }
    if (body is! Map<String, dynamic>) {
      return const LookupFailed('Open Food Facts sent an unexpected answer.');
    }

    return switch (parseOffResponse(body, fetchedAt: _clock().toUtc())) {
      OffFound(:final observation) => LookupFound(observation),
      OffNotFound() => const LookupNotFound(),
    };
  }

  void close() => _client.close();
}
