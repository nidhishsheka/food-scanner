import 'package:material_ui/material_ui.dart';

import '../../acquisition/observation.dart';
import '../../app/alternatives_service.dart';
import '../../data/product_repository.dart';
import '../compare_screen.dart';
import '../result_screen.dart';
import '../services.dart';
import 'grade_badge.dart';

/// "Better options": loads only when asked, since it may use the network.
class AlternativesSection extends StatefulWidget {
  const AlternativesSection({super.key, required this.product});

  final SavedProduct product;

  @override
  State<AlternativesSection> createState() => _AlternativesSectionState();
}

class _AlternativesSectionState extends State<AlternativesSection> {
  AlternativesResult? _result;
  bool _loading = false;

  Future<void> _find() async {
    final service = Services.of(context).alternatives;
    if (service == null) return;
    setState(() => _loading = true);
    final r = await service.find(widget.product);
    if (mounted) {
      setState(() {
        _result = r;
        _loading = false;
      });
    }
  }

  Future<SavedProduct> _save(Observation o) async {
    final repo = Services.of(context).repository;
    final saved = await repo.saveObservation(o);
    await repo.recordScan(saved);
    return saved;
  }

  Future<void> _open(Observation o) async {
    final navigator = Navigator.of(context);
    final saved = await _save(o);
    if (!mounted) return;
    await navigator.push(
      MaterialPageRoute<void>(builder: (_) => ResultScreen(product: saved)),
    );
  }

  Future<void> _compare(Observation o) async {
    final navigator = Navigator.of(context);
    final saved = await _save(o);
    if (!mounted) return;
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => CompareScreen(a: widget.product, b: saved),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = _result;
    if (r == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          key: const Key('findAlternatives'),
          onPressed: _loading ? null : _find,
          icon: _loading
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.travel_explore),
          label: Text(_loading ? 'Looking…' : 'Find better options'),
        ),
      );
    }

    final where = r.categoryLabel == null
        ? 'products you\'ve scanned'
        : '"${r.categoryLabel}" products (your scans and Open Food Facts, '
              'India)';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (r.notice != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(r.notice!, style: theme.textTheme.bodySmall),
          ),
        if (r.items.isEmpty)
          Text(
            r.considered == 0
                ? 'No other $where to compare with yet.'
                : 'None of the ${r.considered} $where has a better grade.',
            key: const Key('noAlternatives'),
          )
        else ...[
          for (final alt in r.items)
            ListTile(
              key: Key(
                'alternative_${alt.item.barcode ?? alt.item.productName}',
              ),
              contentPadding: EdgeInsets.zero,
              leading: GradeBadge.small(label: alt.grade.gradeLabel),
              title: Text(alt.item.productName ?? alt.item.barcode ?? '?'),
              subtitle: Text(
                [
                  ?alt.item.brand,
                  ?outOf100(alt.grade.score100Label),
                ].join(' · '),
              ),
              trailing: TextButton(
                key: Key('compare_${alt.item.barcode ?? alt.item.productName}'),
                onPressed: () => _compare(alt.item),
                child: const Text('Compare'),
              ),
              onTap: () => _open(alt.item),
            ),
          Text(
            'Graded by this app among ${r.considered} $where. '
            'Open Food Facts doesn\'t list every product.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}
