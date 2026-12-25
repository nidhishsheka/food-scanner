import 'package:material_ui/material_ui.dart';

import '../ai/ai_client.dart';
import '../ai/ai_settings.dart';
import '../ai/prompts.dart';
import 'services.dart';

/// Sets up the optional AI explanations. Nothing is sent anywhere until
/// the user turns them on and asks for an explanation.
class AiSettingsScreen extends StatefulWidget {
  const AiSettingsScreen({super.key});

  @override
  State<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends State<AiSettingsScreen> {
  late AiSettings _settings;
  final _address = TextEditingController();
  final _model = TextEditingController();
  final _key = TextEditingController();
  bool _loaded = false;
  bool _testing = false;
  bool _showKey = false;
  String? _testResult;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _settings = Services.of(context).ai!.settings;
    _address.text = _settings.baseUrl;
    _model.text = _settings.model;
    _key.text = _settings.apiKey;
  }

  @override
  void dispose() {
    _address.dispose();
    _model.dispose();
    _key.dispose();
    super.dispose();
  }

  AiSettings get _current => _settings.copyWith(
    baseUrl: _address.text.trim(),
    model: _model.text.trim(),
    apiKey: _key.text.trim(),
  );

  Future<void> _chooseProvider() async {
    final chosen = await showDialog<AiProvider>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('AI service'),
        children: [
          for (final p in AiProvider.values)
            SimpleDialogOption(
              key: Key('provider_${p.name}'),
              onPressed: () => Navigator.of(context).pop(p),
              child: Text(p.label),
            ),
        ],
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _settings = _current.copyWith(provider: chosen, baseUrl: '');
      _address.clear();
      _testResult = null;
    });
  }

  Future<void> _test() async {
    final s = _current.copyWith(enabled: true);
    final problem = s.problem;
    if (problem != null) {
      setState(() => _testResult = problem);
      return;
    }
    setState(() {
      _testing = true;
      _testResult = null;
    });
    final reply = await Services.of(context).ai!.clientFor(s).chat(const [
      ChatMessage('user', 'Reply with the single word OK.'),
    ]);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testResult = switch (reply) {
        AiAnswer() => 'Connected. The model answered.',
        AiError(:final message) => message,
      };
    });
  }

  Future<void> _save() async {
    final s = _current;
    if (s.enabled && s.problem != null) {
      setState(() => _testResult = s.problem);
      return;
    }
    final navigator = Navigator.of(context);
    await Services.of(context).ai!.update(s);
    await navigator.maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = _settings.provider;
    return Scaffold(
      appBar: AppBar(title: const Text('AI explanations')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Optional. When on, you can ask an AI model to explain a result '
            'in plain words. It only sees the facts this app already shows '
            '(grade, nutrition values, insights, ingredients), never your '
            'history or photos. Grades never depend on it.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('aiEnabled'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Use AI explanations'),
            value: _settings.enabled,
            onChanged: (v) => setState(() {
              _settings = _current.copyWith(enabled: v);
            }),
          ),
          ListTile(
            key: const Key('aiProvider'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Service'),
            subtitle: Text(provider.label),
            trailing: const Icon(Icons.arrow_drop_down),
            onTap: _chooseProvider,
          ),
          TextField(
            key: const Key('aiAddress'),
            controller: _address,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: 'Address',
              hintText: provider.baseUrl.isEmpty
                  ? 'https://…/v1'
                  : provider.baseUrl,
              helperText: provider.baseUrl.isEmpty
                  ? 'An OpenAI-compatible API address.'
                  : 'Leave empty to use the default.',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('aiModel'),
            controller: _model,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Model',
              helperText: 'The model name exactly as the service lists it.',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('aiKey'),
            controller: _key,
            obscureText: !_showKey,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: provider.needsKey ? 'API key' : 'API key (optional)',
              helperText: 'Stored only on this device, in secure storage.',
              suffixIcon: IconButton(
                tooltip: _showKey ? 'Hide' : 'Show',
                icon: Icon(_showKey ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _showKey = !_showKey),
              ),
            ),
          ),
          if (provider == AiProvider.ollama) ...[
            const SizedBox(height: 12),
            Text(
              'On a phone, "localhost" is the phone itself. Run Ollama on '
              'your computer with OLLAMA_HOST=0.0.0.0 and enter its Wi-Fi '
              'address, e.g. http://192.168.1.5:11434/v1.',
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              OutlinedButton(
                key: const Key('aiTest'),
                onPressed: _testing ? null : _test,
                child: Text(_testing ? 'Testing…' : 'Test connection'),
              ),
              const Spacer(),
              FilledButton(
                key: const Key('aiSave'),
                onPressed: _save,
                child: const Text('Save'),
              ),
            ],
          ),
          if (_testResult != null) ...[
            const SizedBox(height: 12),
            Text(_testResult!, key: const Key('aiTestResult')),
          ],
          const SizedBox(height: 24),
          Text(
            'Requests go straight from this device to the service you choose, '
            'under that service\'s terms and pricing.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
