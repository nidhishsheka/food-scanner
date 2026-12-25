import 'ai_settings.dart';

/// Where AI settings live. The API key must be stored securely.
abstract interface class AiSettingsStore {
  Future<AiSettings> load();
  Future<void> save(AiSettings settings);
}

class MemoryAiSettingsStore implements AiSettingsStore {
  MemoryAiSettingsStore([this.settings = const AiSettings()]);
  AiSettings settings;

  @override
  Future<AiSettings> load() async => settings;

  @override
  Future<void> save(AiSettings settings) async => this.settings = settings;
}
