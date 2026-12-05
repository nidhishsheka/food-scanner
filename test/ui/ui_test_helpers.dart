import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/observation.dart';
import 'package:food_scanner/acquisition/product_source.dart';
import 'package:food_scanner/app/lookup_service.dart';
import 'package:food_scanner/data/memory_product_repository.dart';
import 'package:food_scanner/nutrition/nutrient.dart';
import 'package:food_scanner/nutrition/nutrition_facts.dart';
import 'package:food_scanner/ui/services.dart';
import 'package:material_ui/material_ui.dart';

class StubSource implements ProductSource {
  StubSource([this.result = const LookupNotFound()]);
  final LookupResult result;

  @override
  Future<LookupResult> lookup(String barcode) async => result;
}

AppServices testServices({
  ProductSource? source,
  MemoryProductRepository? repository,
}) {
  final repo = repository ?? MemoryProductRepository();
  return AppServices(
    repository: repo,
    lookup: LookupService(source: source ?? StubSource(), repository: repo),
  );
}

/// Makes the test screen tall so long result pages are fully built.
void useTallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

RawNutrient _n(Nutrient n, double v) => RawNutrient(
  nutrient: n,
  value: v,
  unit: n.unit,
  per: Basis.per100g,
  source: ValueSource.manual,
  verified: true,
);

/// A complete biscuit label entered by hand.
Observation biscuitObservation() => Observation(
  source: ValueSource.manual,
  // Noon UTC: the same calendar day in every time zone from UTC−11 to UTC+11.
  observedAt: DateTime.utc(2026, 12, 5, 12),
  barcode: '8901234567890',
  productName: 'Cream biscuits',
  brand: 'Test Brand',
  categoriesTags: const ['en:biscuits'],
  basis: Basis.per100g,
  servingSize: 30,
  servingUnit: 'g',
  nutrients: [
    _n(Nutrient.energyKcal, 480),
    _n(Nutrient.protein, 7),
    _n(Nutrient.carbohydrates, 70),
    _n(Nutrient.sugars, 25),
    _n(Nutrient.addedSugars, 22),
    _n(Nutrient.fat, 19),
    _n(Nutrient.saturatedFat, 9),
    _n(Nutrient.fibre, 2),
    _n(Nutrient.sodium, 350),
  ],
);
