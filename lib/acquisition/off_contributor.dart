import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'observation.dart';
import 'off_contribution_fields.dart';

/// The user's own Open Food Facts account. Used for one request; never
/// stored by the app.
class OffCredentials {
  const OffCredentials(this.userId, this.password);
  final String userId;
  final String password;
}

sealed class ContributionResult {
  const ContributionResult();
}

class ContributionSaved extends ContributionResult {
  const ContributionSaved();
}

class ContributionFailed extends ContributionResult {
  const ContributionFailed(this.message);
  final String message;
}

/// Sends a label to Open Food Facts, with the user's consent and account.
abstract interface class Contributor {
  /// True when sending to the Open Food Facts test server.
  bool get isTestServer;

  Future<ContributionResult> contribute(
    Observation observation,
    OffCredentials credentials,
  );
}

class OffContributor implements Contributor {
  OffContributor({
    required this.baseUrl,
    required this.appVersion,
    this.basicAuth,
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client();

  /// Debug builds write to the test server, so nothing real is published
  /// while developing. Its basic-auth login is public ("off:off").
  factory OffContributor.forBuild({
    required bool release,
    required String appVersion,
    http.Client? client,
  }) => release
      ? OffContributor(
          baseUrl: 'https://world.openfoodfacts.org',
          appVersion: appVersion,
          client: client,
        )
      : OffContributor(
          baseUrl: 'https://world.openfoodfacts.net',
          basicAuth: 'off:off',
          appVersion: appVersion,
          client: client,
        );

  final String baseUrl;
  final String appVersion;
  final String? basicAuth;
  final Duration timeout;
  final http.Client _client;

  @override
  bool get isTestServer => !baseUrl.endsWith('.org');

  @override
  Future<ContributionResult> contribute(
    Observation observation,
    OffCredentials credentials,
  ) async {
    if (!canContribute(observation)) {
      return const ContributionFailed('This product can\'t be shared.');
    }
    final fields = {
      ...contributionFields(observation, appVersion: appVersion),
      'user_id': credentials.userId,
      'password': credentials.password,
    };
    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$baseUrl/cgi/product_jqm2.pl'),
            headers: {
              'User-Agent': 'FoodScanner/$appVersion (open source)',
              if (basicAuth != null)
                'Authorization':
                    'Basic ${base64Encode(utf8.encode(basicAuth!))}',
            },
            body: fields,
          )
          .timeout(timeout);
    } on TimeoutException {
      return const ContributionFailed(
        'Open Food Facts took too long to respond.',
      );
    } on SocketException {
      return const ContributionFailed('No internet connection.');
    } on http.ClientException {
      return const ContributionFailed('No internet connection.');
    }

    Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      body = null;
    }
    if (response.statusCode == 200 &&
        body is Map<String, dynamic> &&
        body['status'] == 1) {
      return const ContributionSaved();
    }
    final verbose = body is Map<String, dynamic>
        ? body['status_verbose']?.toString()
        : null;
    return ContributionFailed(switch (verbose) {
      'no user credentials' || 'invalid user' =>
        'Open Food Facts didn\'t accept that username and password.',
      null => 'Open Food Facts returned an error (${response.statusCode}).',
      _ => 'Open Food Facts said: $verbose',
    });
  }
}
