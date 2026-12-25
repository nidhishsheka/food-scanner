// Settings for the optional AI explanations. Pure Dart.
// Off by default; the app is fully usable without them (DECISIONS.md 005).

/// Services that speak the OpenAI-compatible chat API. The user brings
/// their own key (or runs a local model) and picks the model name.
enum AiProvider {
  ollama(
    'Ollama (on your computer, free)',
    'http://localhost:11434/v1',
    needsKey: false,
  ),
  openai('OpenAI', 'https://api.openai.com/v1'),
  gemini(
    'Google Gemini',
    'https://generativelanguage.googleapis.com/v1beta/openai',
  ),
  groq('Groq', 'https://api.groq.com/openai/v1'),
  openrouter('OpenRouter', 'https://openrouter.ai/api/v1'),
  custom('Other (OpenAI-compatible)', '');

  const AiProvider(this.label, this.baseUrl, {this.needsKey = true});

  final String label;
  final String baseUrl;
  final bool needsKey;

  static AiProvider fromName(String? name) => AiProvider.values.firstWhere(
    (p) => p.name == name,
    orElse: () => AiProvider.ollama,
  );
}

class AiSettings {
  const AiSettings({
    this.enabled = false,
    this.provider = AiProvider.ollama,
    this.baseUrl = '',
    this.model = '',
    this.apiKey = '',
  });

  final bool enabled;
  final AiProvider provider;

  /// Defaults to the provider's URL when empty.
  final String baseUrl;
  final String model;
  final String apiKey;

  String get effectiveBaseUrl {
    final url = baseUrl.trim().isEmpty ? provider.baseUrl : baseUrl.trim();
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  /// Enough to make a request.
  bool get isUsable =>
      enabled &&
      effectiveBaseUrl.isNotEmpty &&
      model.trim().isNotEmpty &&
      (!provider.needsKey || apiKey.trim().isNotEmpty);

  /// Why it can't be used yet, for the settings screen.
  String? get problem {
    if (effectiveBaseUrl.isEmpty) return 'Enter the service address.';
    if (model.trim().isEmpty) return 'Enter a model name.';
    if (provider.needsKey && apiKey.trim().isEmpty) {
      return 'Enter your API key.';
    }
    return null;
  }

  AiSettings copyWith({
    bool? enabled,
    AiProvider? provider,
    String? baseUrl,
    String? model,
    String? apiKey,
  }) => AiSettings(
    enabled: enabled ?? this.enabled,
    provider: provider ?? this.provider,
    baseUrl: baseUrl ?? this.baseUrl,
    model: model ?? this.model,
    apiKey: apiKey ?? this.apiKey,
  );
}
