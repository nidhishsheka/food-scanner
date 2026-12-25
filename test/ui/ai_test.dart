import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/ai/ai_settings.dart';
import 'package:food_scanner/ai/settings_store.dart';
import 'package:food_scanner/data/memory_product_repository.dart';
import 'package:food_scanner/ui/about_screen.dart';
import 'package:food_scanner/ui/ai_controller.dart';
import 'package:food_scanner/ui/ai_settings_screen.dart';
import 'package:food_scanner/ui/result_screen.dart';
import 'package:food_scanner/ui/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_helpers.dart';

const _ready = AiSettings(enabled: true, model: 'llama3.2');

Future<void> _showResult(WidgetTester tester, AiController? ai) async {
  useTallScreen(tester);
  final repo = MemoryProductRepository();
  final product = await repo.saveObservation(biscuitObservation());
  await tester.pumpWidget(
    Services(
      services: testServices(repository: repo, ai: ai),
      child: MaterialApp(home: ResultScreen(product: product)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('AI section is hidden while AI is off', (tester) async {
    await _showResult(tester, testAi());
    expect(find.byKey(const Key('aiExplain')), findsNothing);
    expect(find.text('In plain words'), findsNothing);
  });

  testWidgets('explains from the facts, and flags invented numbers', (
    tester,
  ) async {
    final client = FakeAiClient(
      answer:
          'Grade E: 24 points, mostly from saturated fat. It also has 12 g of fibre.',
    );
    await _showResult(tester, testAi(settings: _ready, client: client));

    await tester.tap(find.byKey(const Key('aiExplain')));
    await tester.pumpAndSettle();

    expect(find.textContaining('mostly from saturated fat'), findsOneWidget);
    expect(find.byKey(const Key('aiUnchecked')), findsOneWidget);
    expect(
      find.textContaining('Not in this product\'s data: 12'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('aiExplain')), findsNothing);

    final sent = client.requests.single;
    expect(sent.first.role, 'system');
    expect(sent[1].content, contains('"product": "Cream biscuits"'));
    expect(sent[1].content, contains('"grade": "E"'));

    // A follow-up question carries the explanation as history.
    await tester.enterText(find.byKey(const Key('aiQuestion')), 'Is it salty?');
    await tester.tap(find.byKey(const Key('aiAsk')));
    await tester.pumpAndSettle();
    expect(find.text('Is it salty?'), findsOneWidget);
    expect(client.requests, hasLength(2));
    expect(client.requests.last.length, 6);
  });

  testWidgets('service errors are shown, not hidden', (tester) async {
    await _showResult(
      tester,
      testAi(
        settings: _ready,
        client: FakeAiClient(error: 'The service didn\'t accept the API key.'),
      ),
    );
    await tester.tap(find.byKey(const Key('aiExplain')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('aiError')), findsOneWidget);
  });

  testWidgets('turned on but incomplete: asks to finish setup', (tester) async {
    await _showResult(
      tester,
      testAi(settings: const AiSettings(enabled: true)),
    );
    expect(find.byKey(const Key('aiFinishSetup')), findsOneWidget);
    expect(find.text('Enter a model name.'), findsOneWidget);
  });

  testWidgets('settings: choose a service, test it and save', (tester) async {
    final store = MemoryAiSettingsStore();
    final client = FakeAiClient(answer: 'OK');
    final ai = AiController(store: store, clientFactory: (_) => client);
    useTallScreen(tester);
    await tester.pumpWidget(
      Services(
        services: testServices(ai: ai),
        child: const MaterialApp(home: AiSettingsScreen()),
      ),
    );

    await tester.tap(find.byKey(const Key('aiEnabled')));
    await tester.tap(find.byKey(const Key('aiProvider')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('provider_groq')));
    await tester.pumpAndSettle();
    expect(find.text('Groq'), findsOneWidget);

    // Groq needs a key.
    await tester.enterText(find.byKey(const Key('aiModel')), 'some-model');
    await tester.tap(find.byKey(const Key('aiTest')));
    await tester.pumpAndSettle();
    expect(find.text('Enter your API key.'), findsOneWidget);
    expect(client.requests, isEmpty);

    await tester.enterText(find.byKey(const Key('aiKey')), 'gsk-test');
    await tester.tap(find.byKey(const Key('aiTest')));
    await tester.pumpAndSettle();
    expect(find.text('Connected. The model answered.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('aiSave')));
    await tester.pumpAndSettle();
    expect(store.settings.enabled, isTrue);
    expect(store.settings.provider, AiProvider.groq);
    expect(store.settings.model, 'some-model');
    expect(store.settings.apiKey, 'gsk-test');
    expect(ai.settings.isUsable, isTrue);
  });

  testWidgets('about screen shows version, disclaimer and licences', (
    tester,
  ) async {
    useTallScreen(tester);
    await tester.pumpWidget(
      Services(
        services: testServices(),
        child: const MaterialApp(home: AboutScreen()),
      ),
    );
    expect(find.text('Version 0.6.0'), findsOneWidget);
    expect(find.text('Not medical advice'), findsOneWidget);
    expect(find.textContaining('Open Database License'), findsOneWidget);
    await tester.tap(find.byKey(const Key('licenses')));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });
}
