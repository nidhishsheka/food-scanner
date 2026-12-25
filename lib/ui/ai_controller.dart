import 'package:flutter/foundation.dart';

import '../ai/ai_client.dart';
import '../ai/ai_settings.dart';
import '../ai/settings_store.dart';

/// Current AI settings, shared by the screens that use them.
class AiController extends ChangeNotifier {
  AiController({
    required this.store,
    this.settings = const AiSettings(),
    AiClient Function(AiSettings)? clientFactory,
  }) : _clientFactory = clientFactory ?? OpenAiCompatibleClient.new;

  final AiSettingsStore store;
  final AiClient Function(AiSettings) _clientFactory;
  AiSettings settings;

  AiClient clientFor(AiSettings s) => _clientFactory(s);
  AiClient get client => _clientFactory(settings);

  Future<void> update(AiSettings s) async {
    settings = s;
    notifyListeners();
    await store.save(s);
  }
}
