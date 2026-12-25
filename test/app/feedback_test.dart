import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/app/feedback.dart';
import 'package:food_scanner/data/memory_product_repository.dart';
import 'package:food_scanner/nutrition/category.dart';
import 'package:food_scanner/nutrition/grading.dart';
import 'package:food_scanner/nutrition/normalize.dart';

import 'lookup_service_test.dart' show observation;

void main() {
  test('the message carries what is needed to reproduce a problem', () async {
    final product = await MemoryProductRepository().saveObservation(
      observation(),
    );
    final o = product.observation;
    final result = gradeProduct(
      normalize(o.toNutritionInput()),
      decideCategory(offTags: o.categoriesTags),
    );
    final body = feedbackBody(
      appVersion: '0.7.0',
      product: product,
      result: result,
    );
    expect(body, contains('App version: 0.7.0'));
    expect(body, contains('Barcode: 8901234567890'));
    expect(body, contains('Data from: Open Food Facts'));
    expect(body, contains('Missing: Energy'));

    final mail = feedbackEmailUri(appVersion: '0.7.0', product: product);
    expect(mail.scheme, 'mailto');
    expect(mail.toString(), contains('subject=Food%20Scanner%200.7.0'));
    expect(mail.toString(), isNot(contains('+')));

    final issue = githubIssueUri(appVersion: '0.7.0');
    expect(issue.toString(), startsWith('$repositoryUrl/issues/new?title='));
  });
}
