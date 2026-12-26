import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:food_scanner/data/plan_store.dart';
import 'package:food_scanner/data/product_repository.dart';
import 'package:food_scanner/health/plan.dart';
import 'package:food_scanner/nutrition/nutrient.dart';
import 'package:food_scanner/ui/services.dart';
import 'package:food_scanner/ui/food_for_me.dart';
import 'package:food_scanner/ui/document_review.dart';
import 'ui_test_helpers.dart';

class FakeStore implements PlanStore {
  Plan plan = Plan()
    ..rules.add(const Rule(Nutrient.addedSugars, Scope.daily, 11));
  @override
  Future<Plan> load() async => plan;
  @override
  Future<void> save(Plan value) async {
    plan = value;
  }

  @override
  Future<void> erase() async {
    plan = Plan();
  }
}

void main() {
  testWidgets('consent precedes a ceiling and logging invalidates consent', (
    tester,
  ) async {
    final store = FakeStore();
    final app = testServices();
    final product = SavedProduct(
      productId: 1,
      observationId: 1,
      observation: biscuitObservation(),
    );
    await tester.pumpWidget(
      Services(
        services: AppServices(
          repository: app.repository,
          lookup: app.lookup,
          planStore: store,
        ),
        child: MaterialApp(home: PlanScreen(product: product)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Whole-unit'), findsNothing);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.textContaining('ceiling: 50 g'), findsOneWidget);
    final log = find.text('Log actual intake');
    await tester.scrollUntilVisible(
      log,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(log);
    await tester.pumpAndSettle();
    expect(store.plan.meals.single.values[Nutrient.addedSugars], 6.6);
    expect(find.textContaining('Whole-unit'), findsNothing);
  });
  testWidgets('an imported instruction requires explicit confirmation', (
    tester,
  ) async {
    final plan = Plan();
    await tester.pumpWidget(
      Services(
        services: testServices(),
        child: MaterialApp(home: DocumentReview(plan: plan, labs: false)),
      ),
    );
    await tester.enterText(
      find.byType(TextField),
      'Limit sodium to 1800 mg/day',
    );
    await tester.pump();
    expect(plan.rules, isEmpty);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(plan.rules, isEmpty);
    await tester.tap(find.text('Confirm 1 selected'));
    await tester.pump();
    expect(plan.rules.single.amount, 1800);
  });
}
