import 'package:material_ui/material_ui.dart';

import '../acquisition/off_contribution_fields.dart';
import '../acquisition/off_contributor.dart';
import '../data/product_repository.dart';
import 'services.dart';

/// Shares a label the user entered with Open Food Facts, with their consent
/// and their own account. Shows exactly what will be sent.
class ContributeScreen extends StatefulWidget {
  const ContributeScreen({super.key, required this.product});

  final SavedProduct product;

  @override
  State<ContributeScreen> createState() => _ContributeScreenState();
}

class _ContributeScreenState extends State<ContributeScreen> {
  final _user = TextEditingController();
  final _password = TextEditingController();
  bool _consent = false;
  bool _sending = false;
  String? _error;
  bool _done = false;

  @override
  void dispose() {
    // Credentials are never stored.
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _ready =>
      _consent &&
      _user.text.trim().isNotEmpty &&
      _password.text.isNotEmpty &&
      !_sending;

  Future<void> _send(Contributor contributor) async {
    setState(() {
      _sending = true;
      _error = null;
    });
    final r = await contributor.contribute(
      widget.product.observation,
      OffCredentials(_user.text.trim(), _password.text),
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      switch (r) {
        case ContributionSaved():
          _done = true;
          _password.clear();
        case ContributionFailed(:final message):
          _error = message;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final contributor = Services.of(context).contributor!;
    final fields = contributionFields(
      widget.product.observation,
      appVersion: '',
    );
    final shown = {
      for (final e in fields.entries)
        if (!{'app_name', 'app_version', 'comment', 'lang'}.contains(e.key))
          e.key: e.value,
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Share with Open Food Facts')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (contributor.isTestServer)
            Card(
              color: theme.colorScheme.tertiaryContainer,
              child: const ListTile(
                key: Key('testServerBanner'),
                leading: Icon(Icons.science_outlined),
                title: Text(
                  'Test server: this development build sends to '
                  'world.openfoodfacts.net, so nothing is published.',
                ),
              ),
            ),
          if (_done) ...[
            Card(
              color: theme.colorScheme.secondaryContainer,
              child: const ListTile(
                key: Key('contributionDone'),
                leading: Icon(Icons.check_circle_outline),
                title: Text(
                  'Thanks! The label is on Open Food Facts. Anyone scanning '
                  'this barcode can now see it.',
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ] else ...[
            const Text(
              'Open Food Facts is a free, open database of food products. '
              'Adding this label means the next person who scans this '
              'barcode gets the grade instantly, in any app that uses it.',
            ),
            const SizedBox(height: 16),
            Text('What will be sent', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SelectableText(
                  [
                    for (final e in shown.entries) '${e.key}: ${e.value}',
                  ].join('\n'),
                  key: const Key('contributionFields'),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),
            Text(
              'No photos, history or anything else from your phone is sent. '
              'Contributions are published under the Open Database License '
              'and can be edited by anyone.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Text(
              'Your Open Food Facts account',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Open Food Facts needs an account for edits. It\'s free at '
              'world.openfoodfacts.org. Your password is used for this one '
              'request and never saved.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('offUser'),
              controller: _user,
              autocorrect: false,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Username',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('offPassword'),
              controller: _password,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(),
              ),
            ),
            CheckboxListTile(
              key: const Key('offConsent'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _consent,
              onChanged: (v) => setState(() => _consent = v ?? false),
              title: const Text(
                'I copied these values from the pack and agree to publish '
                'them on Open Food Facts.',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _error!,
                  key: const Key('contributionError'),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            FilledButton(
              key: const Key('sendContribution'),
              onPressed: _ready ? () => _send(contributor) : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: Text(_sending ? 'Sending…' : 'Share'),
            ),
          ],
        ],
      ),
    );
  }
}
