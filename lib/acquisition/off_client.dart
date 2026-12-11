import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'off_parser.dart';
import 'product_source.dart';

/// True in browser builds, where the User-Agent header can't be set.
const _isWeb = bool.fromEnvironment('dart.library.js_interop');

/// Open Food Facts API v2 client. docs/ARCHITECTURE.md "Network".
class OffClient implements ProductSource, ProductSearch {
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

  Uri searchUri(String categoryTag, {int pageSize = 24}) =>
      Uri.parse('$baseUrl/api/v2/search').replace(
        queryParameters: {
          'categories_tags': categoryTag,
          'countries_tags': 'en:india',
          'sort_by': 'nutriscore_score',
          'page_size': '$pageSize',
          'fields': offFields.join(','),
        },
      );

  @override
  Future<SearchResult> searchCategory(String categoryTag) async {
    final http.Response response;
    try {
      response = await _client
          .get(searchUri(categoryTag), headers: _headers)
          .timeout(timeout * 2);
    } on TimeoutException {
      return const SearchFailed('Open Food Facts took too long to respond.');
    } on SocketException {
      return const SearchFailed('No internet connection.', offline: true);
    } on http.ClientException {
      return const SearchFailed('No internet connection.', offline: true);
    }
    if (response.statusCode != 200) {
      return SearchFailed(
        'Open Food Facts returned an error (${response.statusCode}).',
      );
    }
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is! Map<String, dynamic>) {
        return const SearchFailed('Open Food Facts sent an unexpected answer.');
      }
      final now = _clock().toUtc();
      final products = [
        for (final p in (body['products'] as List?) ?? const [])
          if (p is Map<String, dynamic>)
            parseOffProduct(p, fetchedAt: now, code: p['code']?.toString()),
      ];
      return SearchFound(
        products,
        total: (body['count'] as num?)?.toInt() ?? products.length,
      );
    } on FormatException {
      return const SearchFailed('Open Food Facts sent an unreadable answer.');
    }
  }

  Map<String, String> get _headers => {
    // Open Food Facts accepts X-User-Agent from browsers.
    if (_isWeb) 'X-User-Agent': userAgent else 'User-Agent': userAgent,
    'Accept': 'application/json',
  };

  void close() => _client.close();
}
