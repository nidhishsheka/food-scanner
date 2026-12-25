import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/label_scanner.dart';
import 'package:food_scanner/acquisition/observation.dart';
import 'package:food_scanner/acquisition/off_contributor.dart';
import 'package:food_scanner/ai/ai_client.dart';
import 'package:food_scanner/ai/ai_settings.dart';
import 'package:food_scanner/ai/prompts.dart';
import 'package:food_scanner/ai/settings_store.dart';
import 'package:food_scanner/data/benchmark_store.dart';
import 'package:food_scanner/ui/ai_controller.dart';
import 'package:food_scanner/app/alternatives_service.dart';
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
  LabelScanner? labelScanner,
  ProductSearch? search,
  bool alternatives = false,
  Contributor? contributor,
  AiController? ai,
  BenchmarkStore? benchmark,
}) {
  final repo = repository ?? MemoryProductRepository();
  return AppServices(
    repository: repo,
    lookup: LookupService(source: source ?? StubSource(), repository: repo),
    labelScanner: labelScanner,
    alternatives: alternatives || search != null
        ? AlternativesService(repository: repo, search: search)
        : null,
    contributor: contributor,
    ai: ai,
    benchmark: benchmark,
    appVersion: '0.6.0',
  );
}

/// Answers every chat with [answer] (or [error]) and records the requests.
class FakeAiClient implements AiClient {
  FakeAiClient({this.answer = 'Plain answer.', this.error});

  final String answer;
  final String? error;
  final requests = <List<ChatMessage>>[];

  @override
  Future<AiReply> chat(List<ChatMessage> messages) async {
    requests.add(messages);
    return error != null ? AiError(error!) : AiAnswer(answer);
  }
}

AiController testAi({
  AiSettings settings = const AiSettings(),
  AiClient? client,
}) {
  final fake = client ?? FakeAiClient();
  return AiController(
    store: MemoryAiSettingsStore(settings),
    settings: settings,
    clientFactory: (_) => fake,
  );
}

/// Records what would be sent to Open Food Facts.
class FakeContributor implements Contributor {
  FakeContributor([this.result = const ContributionSaved()]);
  final ContributionResult result;
  OffCredentials? lastCredentials;
  Observation? lastObservation;

  @override
  bool get isTestServer => true;

  @override
  Future<ContributionResult> contribute(
    Observation observation,
    OffCredentials credentials,
  ) async {
    lastObservation = observation;
    lastCredentials = credentials;
    return result;
  }
}

/// Pretends to take a photo and returns a fixed reading.
class FakeLabelScanner implements LabelScanner {
  FakeLabelScanner(this.result, {this.cancel = false});
  final LabelScanResult result;
  final bool cancel;
  PhotoSource? lastSource;

  @override
  Future<String?> takePhoto(PhotoSource source) async {
    lastSource = source;
    return cancel ? null : '/tmp/label.jpg';
  }

  @override
  Future<LabelScanResult> read(String imagePath) async => result;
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
Observation biscuitObservation({
  String? ingredients,
  double? packSize,
}) => Observation(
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
  ingredientsText: ingredients,
  packSize: packSize,
  packUnit: packSize == null ? null : 'g',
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
