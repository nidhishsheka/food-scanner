import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../ai/ai_settings.dart';
import '../ai/settings_store.dart';

/// Stores AI settings in the platform keystore (Keychain on iOS,
/// Keystore-backed storage on Android).
class SecureAiSettingsStore implements AiSettingsStore {
  SecureAiSettingsStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<AiSettings> load() async {
    try {
      return AiSettings(
        enabled: await _storage.read(key: 'ai_enabled') == 'true',
        provider: AiProvider.fromName(await _storage.read(key: 'ai_provider')),
        baseUrl: await _storage.read(key: 'ai_base_url') ?? '',
        model: await _storage.read(key: 'ai_model') ?? '',
        apiKey: await _storage.read(key: 'ai_api_key') ?? '',
      );
    } on Exception {
      return const AiSettings();
    }
  }

  @override
  Future<void> save(AiSettings s) async {
    await _storage.write(key: 'ai_enabled', value: '${s.enabled}');
    await _storage.write(key: 'ai_provider', value: s.provider.name);
    await _storage.write(key: 'ai_base_url', value: s.baseUrl);
    await _storage.write(key: 'ai_model', value: s.model);
    await _storage.write(key: 'ai_api_key', value: s.apiKey);
  }
}
