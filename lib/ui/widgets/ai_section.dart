import 'package:material_ui/material_ui.dart';

import '../../ai/ai_client.dart';
import '../../ai/facts_sheet.dart';
import '../../ai/grounding.dart';
import '../../ai/prompts.dart';
import '../../nutrition/explain.dart' show formatNumber;
import '../ai_settings_screen.dart';
import '../services.dart';

class _Turn {
  _Turn(this.question, this.reply, this.unchecked);

  /// Null for the plain-words explanation.
  final String? question;
  final AiReply reply;

  /// Numbers in the answer that aren't in the facts.
  final List<double> unchecked;
}

/// "Explain in plain words" and questions, answered by the user's own AI
/// service from the facts sheet only. Hidden when AI is off.
class AiSection extends StatefulWidget {
  const AiSection({super.key, required this.facts});

  final Map<String, Object?> facts;

  @override
  State<AiSection> createState() => _AiSectionState();
}

class _AiSectionState extends State<AiSection> {
  final _turns = <_Turn>[];
  final _question = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _run(String? question) async {
    final ai = Services.of(context).ai!;
    final history = [
      for (final t in _turns)
        if (t.reply case AiAnswer(:final text))
          (t.question ?? 'Explain.', text),
    ];
    final messages = question == null
        ? explainMessages(widget.facts)
        : questionMessages(widget.facts, history, question);
    setState(() => _busy = true);
    final reply = await ai.client.chat(messages);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _turns.add(
        _Turn(question, reply, switch (reply) {
          AiAnswer(:final text) => ungroundedNumbers(
            text,
            factsJson(widget.facts),
          ),
          AiError() => const [],
        }),
      );
      if (reply is AiAnswer) _question.clear();
    });
  }

  void _ask() {
    final q = _question.text.trim();
    if (q.isEmpty || _busy) return;
    _run(q);
  }

  @override
  Widget build(BuildContext context) {
    final ai = Services.of(context).ai;
    if (ai == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: ai,
      builder: (context, _) {
        final s = ai.settings;
        if (!s.enabled) return const SizedBox.shrink();
        final theme = Theme.of(context);
        if (!s.isUsable) {
          return Card(
            child: ListTile(
              key: const Key('aiFinishSetup'),
              leading: const Icon(Icons.auto_awesome_outlined),
              title: const Text('Finish setting up AI explanations'),
              subtitle: Text(s.problem ?? ''),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AiSettingsScreen(),
                ),
              ),
            ),
          );
        }
        final explained = _turns.any((t) => t.question == null);
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final t in _turns) _TurnView(turn: t),
                if (!explained)
                  OutlinedButton.icon(
                    key: const Key('aiExplain'),
                    onPressed: _busy ? null : () => _run(null),
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: const Text('Explain in plain words'),
                  ),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('aiQuestion'),
                  controller: _question,
                  enabled: !_busy,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _ask(),
                  decoration: InputDecoration(
                    hintText: 'Ask about this product',
                    suffixIcon: IconButton(
                      key: const Key('aiAsk'),
                      tooltip: 'Ask',
                      icon: const Icon(Icons.send),
                      onPressed: _busy ? null : _ask,
                    ),
                  ),
                ),
                if (_busy) ...[
                  const SizedBox(height: 8),
                  const LinearProgressIndicator(),
                ],
                const SizedBox(height: 8),
                Text(
                  'Written by ${s.model} (${s.provider.label}) from the facts '
                  'on this screen. AI can be wrong: the grade and values '
                  'above are what count.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TurnView extends StatelessWidget {
  const _TurnView({required this.turn});

  final _Turn turn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (turn.question != null)
            Text(turn.question!, style: theme.textTheme.titleSmall),
          switch (turn.reply) {
            AiAnswer(:final text) => SelectableText(
              text,
              key: const Key('aiAnswer'),
            ),
            AiError(:final message) => Text(
              message,
              key: const Key('aiError'),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          },
          if (turn.unchecked.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                key: const Key('aiUnchecked'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber,
                    size: 18,
                    color: theme.colorScheme.error,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Not in this product\'s data: '
                      '${turn.unchecked.map(formatNumber).join(', ')}. '
                      'Don\'t rely on these numbers.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
