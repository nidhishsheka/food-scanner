import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'ai_settings.dart';
import 'prompts.dart';

sealed class AiReply {
  const AiReply();
}

class AiAnswer extends AiReply {
  const AiAnswer(this.text);
  final String text;
}

class AiError extends AiReply {
  const AiError(this.message);
  final String message;
}

abstract interface class AiClient {
  Future<AiReply> chat(List<ChatMessage> messages);
}

/// Any service with the OpenAI-compatible `/chat/completions` API:
/// Ollama, OpenAI, Gemini, Groq, OpenRouter and others.
class OpenAiCompatibleClient implements AiClient {
  OpenAiCompatibleClient(
    this.settings, {
    http.Client? client,
    this.timeout = const Duration(seconds: 60),
  }) : _client = client ?? http.Client();

  final AiSettings settings;
  final Duration timeout;
  final http.Client _client;

  @override
  Future<AiReply> chat(List<ChatMessage> messages) async {
    final uri = Uri.parse('${settings.effectiveBaseUrl}/chat/completions');
    final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              if (settings.apiKey.trim().isNotEmpty)
                'Authorization': 'Bearer ${settings.apiKey.trim()}',
            },
            body: jsonEncode({
              'model': settings.model.trim(),
              'messages': [for (final m in messages) m.toJson()],
              'temperature': 0.2,
              'max_tokens': 400,
            }),
          )
          .timeout(timeout);
    } on TimeoutException {
      return const AiError('The AI service took too long to answer.');
    } on http.ClientException {
      return AiError(_unreachable(uri));
    } on FormatException {
      return const AiError('The service address isn\'t valid.');
    }

    switch (response.statusCode) {
      case 200:
        break;
      case 401 || 403:
        return const AiError('The service didn\'t accept the API key.');
      case 404:
        return const AiError('Not found. Check the address and model name.');
      case 429:
        return const AiError(
          'Too many requests, or your usage limit is reached.',
        );
      default:
        return AiError(
          'The AI service returned an error (${response.statusCode}).',
        );
    }

    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      final content =
          (((body as Map)['choices'] as List).first
              as Map)['message']['content'];
      if (content is String && content.trim().isNotEmpty) {
        return AiAnswer(content.trim());
      }
    } on Object {
      // Unexpected shape: fall through.
    }
    return const AiError(
      'The AI service sent an answer the app couldn\'t read.',
    );
  }

  String _unreachable(Uri uri) {
    final local = uri.host == 'localhost' || uri.host == '127.0.0.1';
    return local
        ? 'Couldn\'t reach ${uri.host}. On a phone, "localhost" is the phone '
              'itself: use your computer\'s address on the Wi-Fi instead.'
        : 'Couldn\'t reach ${uri.host}. Check your connection.';
  }
}
