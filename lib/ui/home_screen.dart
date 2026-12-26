import 'food_for_me.dart';
import 'package:material_ui/material_ui.dart';

import '../app/lookup_service.dart';
import '../data/product_repository.dart';
import 'about_screen.dart';
import 'feedback_sheet.dart';
import 'ai_settings_screen.dart';
import 'app.dart';
import 'format.dart';
import 'label_flow.dart';
import 'not_found_screen.dart';
import 'result_screen.dart';
import 'scanner_screen.dart';
import 'services.dart';
import 'widgets/grade_badge.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with RouteAware {
  final _barcode = TextEditingController();
  List<HistoryEntry> _history = const [];
  bool _busy = false;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) routeObserver.subscribe(this, route);
    if (!_loaded) {
      _loaded = true;
      _refreshHistory();
    }
  }

  /// Back on the home screen, however we got here (a screen may have been
  /// replaced by another on the way, e.g. not found → label → result).
  @override
  void didPopNext() => _refreshHistory();

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    _barcode.dispose();
    super.dispose();
  }

  Future<void> _refreshHistory() async {
    final h = await Services.of(context).repository.history();
    if (mounted) setState(() => _history = h);
  }

  Future<void> _scan() async {
    final code = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const ScannerScreen()));
    if (code != null && mounted) await _lookup(code);
  }

  Future<void> _lookup(String code) async {
    if (_busy || code.trim().isEmpty) return;
    setState(() => _busy = true);
    final outcome = await Services.of(context).lookup.lookup(code);
    if (!mounted) return;
    setState(() => _busy = false);

    final messenger = ScaffoldMessenger.of(context);
    switch (outcome) {
      case LookupReady(:final product, :final message):
        await _open(product, notice: message);
      case LookupInvalidBarcode():
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'That barcode doesn\'t look valid. Check the number and try again.',
            ),
          ),
        );
      case LookupProductNotFound(:final barcode):
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => NotFoundScreen(barcode: barcode),
          ),
        );
        await _refreshHistory();
      case LookupError(:final message):
        messenger.showSnackBar(
          SnackBar(
            content: Text(message),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () => _lookup(code),
            ),
          ),
        );
    }
  }

  Future<void> _enterLabel() async {
    await startLabelFlow(context);
    if (mounted) await _refreshHistory();
  }

  Future<void> _open(SavedProduct product, {String? notice}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ResultScreen(product: product, notice: notice),
      ),
    );
    await _refreshHistory();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text(appTitle),
        actions: [
          if (Services.of(context).ai != null)
            IconButton(
              key: const Key('aiSettingsAction'),
              tooltip: 'AI explanations',
              icon: const Icon(Icons.auto_awesome_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AiSettingsScreen(),
                ),
              ),
            ),
          IconButton(
            key: const Key('feedbackAction'),
            tooltip: 'Send feedback',
            icon: const Icon(Icons.feedback_outlined),
            onPressed: () => showFeedbackSheet(context),
          ),
          IconButton(
            key: const Key('aboutAction'),
            tooltip: 'About',
            icon: const Icon(Icons.info_outline),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: _busy ? null : _scan,
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scan a barcode'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('barcodeField'),
                  controller: _barcode,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    labelText: 'Or type the barcode',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: _lookup,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: _busy ? null : () => _lookup(_barcode.text),
                child: const Text('Look up'),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('enterLabelByHand'),
              onPressed: _busy ? null : _enterLabel,
              icon: const Icon(Icons.edit_note),
              label: const Text('No barcode? Add a label'),
            ),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: LinearProgressIndicator(),
            ),
          const SizedBox(height: 32),
          const PlanButton(),
          Text('Recent', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (_history.isEmpty)
            Text(
              'Products you scan will appear here, and stay available offline.',
              style: theme.textTheme.bodyMedium,
            )
          else
            for (final entry in _history)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: GradeBadge.small(label: entry.gradeLabel),
                title: Text(entry.product.displayName),
                subtitle: Text(
                  [
                    ?entry.product.observation.brand,
                    formatDate(entry.scannedAt),
                  ].join(' · '),
                ),
                trailing: entry.scoreLabel == null
                    ? null
                    : Text(
                        outOf100(entry.scoreLabel)!,
                        style: theme.textTheme.titleSmall,
                      ),
                onTap: () => _open(entry.product),
              ),
        ],
      ),
    );
  }
}
