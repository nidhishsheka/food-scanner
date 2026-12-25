import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/label_entry.dart';
import 'package:food_scanner/acquisition/observation.dart';
import 'package:food_scanner/acquisition/product_source.dart';
import 'package:food_scanner/app/lookup_service.dart';
import 'package:food_scanner/data/memory_product_repository.dart';
import 'package:food_scanner/nutrition/nutrient.dart';
import 'package:food_scanner/nutrition/nutrition_facts.dart';

const code = '8901234567890';

Observation observation({double sugars = 25}) => Observation(
  source: ValueSource.off,
  observedAt: DateTime.utc(2026, 12, 5),
  barcode: code,
  productName: 'Test biscuits',
  categoriesTags: const ['en:biscuits'],
  basis: Basis.per100g,
  nutrients: [
    RawNutrient(
      nutrient: Nutrient.sugars,
      value: sugars,
      unit: 'g',
      per: Basis.per100g,
      source: ValueSource.off,
    ),
  ],
);

class FakeSource implements ProductSource {
  FakeSource(this.result);
  LookupResult result;
  int calls = 0;

  @override
  Future<LookupResult> lookup(String barcode) async {
    calls++;
    return result;
  }
}

void main() {
  late MemoryProductRepository repo;
  late FakeSource source;
  late LookupService service;

  setUp(() {
    repo = MemoryProductRepository();
    source = FakeSource(LookupFound(observation()));
    service = LookupService(source: source, repository: repo);
  });

  test('invalid barcode is rejected before any network call', () async {
    final r = await service.lookup('8901234567891');
    expect(r, isA<LookupInvalidBarcode>());
    expect(source.calls, 0);
  });

  test('found online: saved and recorded in history', () async {
    final r = await service.lookup('890 1234 567890');
    expect(r, isA<LookupReady>());
    final ready = r as LookupReady;
    expect(ready.fromCache, isFalse);
    expect(ready.product.displayName, 'Test biscuits');

    final history = await repo.history();
    expect(history, hasLength(1));
    expect(history.first.product.barcode, code);
  });

  test('re-scanning unchanged data adds no new observation', () async {
    await service.lookup(code);
    await service.lookup(code);
    expect(repo.observationCount, 1);

    source.result = LookupFound(observation(sugars: 20));
    await service.lookup(code);
    expect(repo.observationCount, 2);
    expect((await repo.history()), hasLength(1));
  });

  test('offline with a saved copy shows the saved copy', () async {
    await service.lookup(code);
    source.result = const LookupFailed(
      'No internet connection.',
      offline: true,
    );
    final r = await service.lookup(code);
    expect(r, isA<LookupReady>());
    expect((r as LookupReady).fromCache, isTrue);
    expect(r.message, contains('offline'));
  });

  test('offline without a saved copy is an error', () async {
    source.result = const LookupFailed(
      'No internet connection.',
      offline: true,
    );
    final r = await service.lookup(code);
    expect(r, isA<LookupError>());
    expect((r as LookupError).offline, isTrue);
  });

  test(
    'a label you entered is shown without an Open Food Facts notice',
    () async {
      final manual = Observation(
        source: ValueSource.manual,
        observedAt: DateTime.utc(2026, 12, 5),
        barcode: code,
        productName: 'Local namkeen',
        basis: Basis.per100g,
        nutrients: const [],
      );
      await repo.saveObservation(manual);
      source.result = const LookupNotFound();
      final r = await service.lookup(code);
      expect(r, isA<LookupReady>());
      expect((r as LookupReady).fromCache, isFalse);
      expect(r.message, isNull);
      expect(r.product.displayName, 'Local namkeen');
    },
  );

  test(
    'values you added stay in use while Open Food Facts has fewer',
    () async {
      RawNutrient raw(Nutrient n, double v, String unit) => RawNutrient(
        nutrient: n,
        value: v,
        unit: unit,
        per: Basis.per100g,
        source: ValueSource.manual,
      );
      final label = Observation(
        source: ValueSource.manual,
        observedAt: DateTime.utc(2026, 12, 6),
        barcode: code,
        productName: 'Test biscuits',
        basis: Basis.per100g,
        nutrients: [
          raw(Nutrient.energyKcal, 480, 'kcal'),
          raw(Nutrient.sugars, 25, 'g'),
          raw(Nutrient.saturatedFat, 9, 'g'),
          raw(Nutrient.sodium, 350, 'mg'),
          raw(Nutrient.protein, 7, 'g'),
        ],
      );
      await repo.saveObservation(label);
      // Open Food Facts only has sugars.
      final r = await service.lookup(code);
      expect((r as LookupReady).product.observation.source, ValueSource.manual);
      expect(gradeCompleteness(label), 5);
      expect(gradeCompleteness(observation()), 1);
    },
  );

  test('corrections are stored per observation', () async {
    final saved = await repo.saveObservation(observation());
    await repo.saveCorrections(saved, const [
      FieldCorrection(field: 'sugars', extracted: '52 g', corrected: '25 g'),
    ]);
    await repo.saveCorrections(saved, const []);
    expect(repo.corrections[saved.observationId], hasLength(1));
  });

  test('not found and never saved', () async {
    source.result = const LookupNotFound();
    final r = await service.lookup(code);
    expect(r, isA<LookupProductNotFound>());
    expect((r as LookupProductNotFound).barcode, code);
  });
}
