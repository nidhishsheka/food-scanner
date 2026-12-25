import 'package:material_ui/material_ui.dart';

import '../app/alternatives_service.dart';
import '../compare/compare.dart';
import '../data/product_repository.dart';
import '../nutrition/explain.dart' show formatNumber;
import '../nutrition/normalize.dart';
import '../nutrition/nutrient.dart';
import 'services.dart';
import 'widgets/grade_badge.dart';
import 'widgets/result_sections.dart';

const _goodColor = Color(0xFF2E7D32);

/// Two products side by side, per 100 g / 100 ml.
class CompareScreen extends StatefulWidget {
  const CompareScreen({super.key, required this.a, this.b});

  final SavedProduct a;

  /// When null, the user picks from their history.
  final SavedProduct? b;

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  late SavedProduct? _b = widget.b;
  List<HistoryEntry>? _history;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_history == null) _load();
  }

  Future<void> _load() async {
    _history = const [];
    final h = await Services.of(context).repository.history(limit: 200);
    if (mounted) setState(() => _history = h);
  }

  @override
  Widget build(BuildContext context) {
    final b = _b;
    return Scaffold(
      appBar: AppBar(title: const Text('Compare')),
      body: b == null ? _picker(context) : _comparison(context, widget.a, b),
    );
  }

  Widget _picker(BuildContext context) {
    final others = [
      for (final h in _history ?? const <HistoryEntry>[])
        if (h.product.productId != widget.a.productId) h,
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Compare ${widget.a.displayName} with…',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (others.isEmpty)
          const Text(
            'Scan another product first, then come back to compare them. '
            'You can also use "Better options" to find products to compare.',
          )
        else
          for (final h in others)
            ListTile(
              key: Key('pick_${h.product.productId}'),
              contentPadding: EdgeInsets.zero,
              leading: GradeBadge.small(label: h.gradeLabel),
              title: Text(h.product.displayName),
              subtitle: Text(
                [
                  ?h.product.observation.brand,
                  ?outOf100(h.scoreLabel),
                ].join(' · '),
              ),
              onTap: () => setState(() => _b = h.product),
            ),
      ],
    );
  }

  Widget _comparison(BuildContext context, SavedProduct a, SavedProduct b) {
    final theme = Theme.of(context);
    final factsA = normalize(a.observation.toNutritionInput());
    final factsB = normalize(b.observation.toNutritionInput());
    final gradeA = gradeObservation(
      a.observation,
      override: a.categoryOverride,
    );
    final gradeB = gradeObservation(
      b.observation,
      override: b.categoryOverride,
    );
    final c = compareProducts(
      factsA: factsA,
      gradeA: gradeA,
      factsB: factsB,
      gradeB: gradeB,
    );
    final per = factsA.isLiquid && factsB.isLiquid ? '100 ml' : '100 g';

    String names(List<Nutrient> ns) {
      final words = [
        for (final n in ns)
          switch (n) {
            Nutrient.energyKcal => 'calories',
            Nutrient.sodium => 'salt',
            _ => n.label.toLowerCase(),
          },
      ];
      if (words.length <= 1) return words.join();
      return '${words.sublist(0, words.length - 1).join(', ')} and ${words.last}';
    }

    String sideSummary(String name, Better side) {
      final lessOf = [
        for (final r in c.rows)
          if (r.better == side &&
              comparedNutrients.firstWhere((x) => x.$1 == r.nutrient).$2)
            r.nutrient,
      ];
      final moreOf = [
        for (final r in c.rows)
          if (r.better == side &&
              !comparedNutrients.firstWhere((x) => x.$1 == r.nutrient).$2)
            r.nutrient,
      ];
      final parts = [
        if (lessOf.isNotEmpty) 'less ${names(lessOf)}',
        if (moreOf.isNotEmpty) 'more ${names(moreOf)}',
      ];
      return parts.isEmpty ? '' : '$name has ${parts.join(', and ')}.';
    }

    final overall = switch (c.overall) {
      Better.a => '${a.displayName} has the better grade.',
      Better.b => '${b.displayName} has the better grade.',
      Better.same => 'Both have the same grade.',
      Better.unknown =>
        'At least one product has no single grade, so only the nutrients '
            'are compared.',
    };

    String cell(Nutrient n, double? v) {
      if (v == null) return '—';
      return switch (n) {
        Nutrient.energyKcal => '${v.round()} kcal',
        Nutrient.sodium => '${v.round()} mg',
        _ => '${formatNumber(v, decimals: 1)} g',
      };
    }

    Widget valueCell(String text, bool better) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (better)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Icon(Icons.check, size: 16, color: _goodColor),
            ),
          Flexible(
            child: Text(
              text,
              style: better
                  ? const TextStyle(
                      color: _goodColor,
                      fontWeight: FontWeight.w700,
                    )
                  : null,
            ),
          ),
        ],
      ),
    );

    Widget header(SavedProduct p, String? label, String? score) => Column(
      children: [
        GradeBadge.small(label: label),
        if (score != null) ...[
          const SizedBox(height: 4),
          Text(outOf100(score)!, style: theme.textTheme.titleMedium),
        ],
        const SizedBox(height: 6),
        Text(
          p.displayName,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall,
        ),
        if (p.observation.brand != null)
          Text(p.observation.brand!, style: theme.textTheme.bodySmall),
      ],
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: header(a, gradeA.gradeLabel, gradeA.score100Label)),
            const SizedBox(width: 12),
            Expanded(child: header(b, gradeB.gradeLabel, gradeB.score100Label)),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  overall,
                  key: const Key('compareOverall'),
                  style: theme.textTheme.titleMedium,
                ),
                for (final line in [
                  sideSummary(a.displayName, Better.a),
                  sideSummary(b.displayName, Better.b),
                ])
                  if (line.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(line),
                    ),
              ],
            ),
          ),
        ),
        for (final w in c.warnings)
          Card(
            color: theme.colorScheme.tertiaryContainer,
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(w),
            ),
          ),
        SectionTitle('Per $per'),
        Table(
          columnWidths: const {0: FlexColumnWidth(1.2)},
          border: TableBorder(
            horizontalInside: BorderSide(color: theme.dividerColor),
          ),
          children: [
            for (final r in c.rows)
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(r.nutrient.label),
                  ),
                  valueCell(cell(r.nutrient, r.a), r.better == Better.a),
                  valueCell(cell(r.nutrient, r.b), r.better == Better.b),
                ],
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Ticks mark the better value. Differences under 5% count as about '
          'the same.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          key: const Key('compareChange'),
          onPressed: () => setState(() => _b = null),
          icon: const Icon(Icons.swap_horiz),
          label: const Text('Compare with something else'),
        ),
      ],
    );
  }
}
