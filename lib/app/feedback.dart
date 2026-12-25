// What a feedback message contains. Pure Dart: the UI only opens it.

import '../data/product_repository.dart';
import '../nutrition/grading.dart';

/// Where feedback goes. Change these if you fork the app.
const feedbackEmail = 'hnsheka.career@gmail.com';
const repositoryUrl = 'https://github.com/nidhishsheka/food-scanner';

/// The facts someone fixing a problem needs, filled in for the tester.
String feedbackBody({
  required String appVersion,
  SavedProduct? product,
  GradeResult? result,
}) {
  final o = product?.observation;
  final lines = [
    'What happened, or what would you change?',
    '',
    '',
    '---',
    'App version: $appVersion',
    if (product != null) ...[
      'Product: ${product.displayName}',
      if (o?.brand != null) 'Brand: ${o!.brand}',
      if (product.barcode != null) 'Barcode: ${product.barcode}',
      'Data from: ${o!.source.label}',
    ],
    if (result != null) ...[
      'Shown: ${_shown(result)}',
      'Scored as: ${result.category.category.label} (${result.category.source.name})',
      if (result.missing.isNotEmpty)
        'Missing: ${result.missing.map((m) => m.label).join(', ')}',
    ],
  ];
  return lines.join('\n');
}

String _shown(GradeResult r) => [
  if (r.score100Label != null) '${r.score100Label}/100',
  if (r.gradeLabel != null) 'grade ${r.gradeLabel}',
  if (r.score != null) '${r.score} points',
  r.status.name,
].join(', ');

String feedbackSubject({required String appVersion, SavedProduct? product}) =>
    product == null
    ? 'Food Scanner $appVersion: feedback'
    : 'Food Scanner $appVersion: ${product.displayName}';

Uri feedbackEmailUri({
  required String appVersion,
  SavedProduct? product,
  GradeResult? result,
}) => Uri(
  scheme: 'mailto',
  path: feedbackEmail,
  query: _query({
    'subject': feedbackSubject(appVersion: appVersion, product: product),
    'body': feedbackBody(
      appVersion: appVersion,
      product: product,
      result: result,
    ),
  }),
);

Uri githubIssueUri({
  required String appVersion,
  SavedProduct? product,
  GradeResult? result,
}) => Uri.parse('$repositoryUrl/issues/new').replace(
  queryParameters: {
    'title': feedbackSubject(appVersion: appVersion, product: product),
    'body': feedbackBody(
      appVersion: appVersion,
      product: product,
      result: result,
    ),
  },
);

/// mailto needs %20, not +, for spaces (RFC 6068).
String _query(Map<String, String> params) => params.entries
    .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
    .join('&');
