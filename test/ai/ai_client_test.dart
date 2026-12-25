import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/ai/ai_client.dart';
import 'package:food_scanner/ai/ai_settings.dart';
import 'package:food_scanner/ai/prompts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _settings = AiSettings(
  enabled: true,
  provider: AiProvider.openai,
  model: 'test-model',
  apiKey: 'sk-test',
);

void main() {
  test('sends an OpenAI-compatible request and reads the answer', () async {
    late http.Request sent;
    final client = OpenAiCompatibleClient(
      _settings,
      client: MockClient((request) async {
        sent = request;
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'role': 'assistant', 'content': ' Hello. '},
              },
            ],
          }),
          200,
        );
      }),
    );
    final reply = await client.chat(const [ChatMessage('user', 'Hi')]);
    expect(reply, isA<AiAnswer>());
    expect((reply as AiAnswer).text, 'Hello.');
    expect(sent.url.toString(), 'https://api.openai.com/v1/chat/completions');
    expect(sent.headers['Authorization'], 'Bearer sk-test');
    final body = jsonDecode(sent.body) as Map;
    expect(body['model'], 'test-model');
    expect(body['messages'], [
      {'role': 'user', 'content': 'Hi'},
    ]);
    expect(body['temperature'], 0.2);
  });

  test('no key, no Authorization header (local Ollama)', () async {
    late http.Request sent;
    final client = OpenAiCompatibleClient(
      const AiSettings(enabled: true, model: 'llama3.2'),
      client: MockClient((request) async {
        sent = request;
        return http.Response('{"choices":[{"message":{"content":"ok"}}]}', 200);
      }),
    );
    await client.chat(const [ChatMessage('user', 'Hi')]);
    expect(sent.url.host, 'localhost');
    expect(sent.headers.containsKey('Authorization'), isFalse);
  });

  test('errors become readable messages', () async {
    Future<String> errorFor(http.Response response) async {
      final reply = await OpenAiCompatibleClient(
        _settings,
        client: MockClient((_) async => response),
      ).chat(const []);
      return (reply as AiError).message;
    }

    expect(await errorFor(http.Response('', 401)), contains('API key'));
    expect(await errorFor(http.Response('', 404)), contains('model name'));
    expect(await errorFor(http.Response('', 429)), contains('limit'));
    expect(await errorFor(http.Response('', 500)), contains('(500)'));
    expect(await errorFor(http.Response('{"x":1}', 200)), contains('couldn'));
  });

  test('unreachable localhost explains the phone case', () async {
    final reply = await OpenAiCompatibleClient(
      const AiSettings(enabled: true, model: 'm'),
      client: MockClient((_) async => throw http.ClientException('refused')),
    ).chat(const []);
    expect((reply as AiError).message, contains('your computer'));
  });
}
