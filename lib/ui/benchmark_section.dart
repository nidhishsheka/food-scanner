import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'services.dart';

/// About → "Help build the benchmark": switch benchmark mode on, export
/// the records with their photos, clear them.
class BenchmarkSection extends StatefulWidget {
  const BenchmarkSection({super.key});

  @override
  State<BenchmarkSection> createState() => _BenchmarkSectionState();
}

class _BenchmarkSectionState extends State<BenchmarkSection> {
  bool? _on;
  int _count = 0;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_on == null) _load();
  }

  Future<void> _load() async {
    final store = Services.of(context).benchmark;
    if (store == null) return;
    final on = await store.enabled();
    final count = await store.count();
    if (!mounted) return;
    setState(() {
      _on = on;
      _count = count;
    });
  }

  Future<void> _export() async {
    final store = Services.of(context).benchmark!;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final files = await store.exportFiles();
      if (files.isEmpty) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [for (final f in files) XFile(f)],
          subject: 'Food Scanner benchmark: $_count products',
          text:
              'Benchmark records ($_count products). Put these files in '
              'dataset/ipfb/ and run scripts/evaluate_benchmark.dart.',
        ),
      );
    } on Exception {
      messenger.showSnackBar(
        const SnackBar(content: Text('Couldn\'t export the records.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clear() async {
    final store = Services.of(context).benchmark!;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete the benchmark records?'),
        content: Text(
          'This deletes $_count records and their photos from this phone. '
          'Export them first if you haven\'t. Your products and history '
          'stay.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('benchmarkClearConfirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    await store.clear();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final store = Services.of(context).benchmark;
    if (store == null || _on == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8),
          child: Text(
            'Help build the benchmark',
            style: theme.textTheme.titleMedium,
          ),
        ),
        Text(
          'When this is on, every label you photograph and check is also '
          'kept as a test case: the photo, what the reader saw and the '
          'values you confirmed. Exported records measure how well the '
          'app reads Indian labels. Check every value carefully against '
          'the pack: your values are treated as the truth.',
          style: theme.textTheme.bodyMedium,
        ),
        SwitchListTile(
          key: const Key('benchmarkMode'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Benchmark mode'),
          subtitle: Text(
            '$_count product${_count == 1 ? '' : 's'} recorded on this phone',
            key: const Key('benchmarkCount'),
          ),
          value: _on!,
          onChanged: (v) async {
            await store.setEnabled(v);
            await _load();
          },
        ),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              key: const Key('benchmarkExport'),
              onPressed: _count == 0 || _busy ? null : _export,
              icon: const Icon(Icons.ios_share),
              label: const Text('Export records and photos'),
            ),
            TextButton(
              key: const Key('benchmarkClear'),
              onPressed: _count == 0 ? null : _clear,
              child: const Text('Delete records'),
            ),
          ],
        ),
      ],
    );
  }
}
