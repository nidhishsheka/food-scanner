// Instructions for the AI. Pure Dart.

import 'facts_sheet.dart';

const promptVersion = 'ai-prompt-0.1';

const systemPrompt = '''
You explain one packaged food product to a shopper in India.
The user gives you FACTS as JSON. The app computed them from the product's label using published rules. Follow these rules strictly:
- Use only the FACTS. Do not add numbers, nutrients, ingredients, health effects, diseases or advice that are not in the FACTS.
- Never change or argue with the grade. It comes from the Nutri-Score 2023 algorithm.
- If the FACTS don't answer a question, say the app doesn't have that information.
- Don't give medical advice. For allergies or health conditions, say to check the pack and ask a doctor.
- Plain, friendly English. Short sentences. No headings, no tables, no markdown.''';

class ChatMessage {
  const ChatMessage(this.role, this.content);

  /// `system`, `user` or `assistant`.
  final String role;
  final String content;

  Map<String, String> toJson() => {'role': role, 'content': content};
}

List<ChatMessage> _base(Map<String, Object?> facts) => [
  const ChatMessage('system', systemPrompt),
  ChatMessage('user', 'FACTS:\n${factsJson(facts)}'),
  const ChatMessage('assistant', 'Understood. I will use only these facts.'),
];

/// A short plain-language summary.
List<ChatMessage> explainMessages(Map<String, Object?> facts) => [
  ..._base(facts),
  const ChatMessage(
    'user',
    'In under 100 words, explain what this product\'s grade means and the '
        'two or three things that matter most for someone deciding whether '
        'to buy it.',
  ),
];

/// A question about the product, with earlier questions and answers.
List<ChatMessage> questionMessages(
  Map<String, Object?> facts,
  List<(String question, String answer)> history,
  String question,
) => [
  ..._base(facts),
  for (final (q, a) in history) ...[
    ChatMessage('user', q),
    ChatMessage('assistant', a),
  ],
  ChatMessage(
    'user',
    '$question\n(Answer in under 80 words, from the FACTS only.)',
  ),
];
