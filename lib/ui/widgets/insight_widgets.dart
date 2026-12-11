import 'package:material_ui/material_ui.dart';

import '../../ingredients/additives.dart';
import '../../ingredients/allergens.dart';
import '../../ingredients/analysis.dart';
import '../../insights/insights.dart';
import '../../nutrition/explain.dart' show formatNumber;
import '../../nutrition/nutrient.dart';
import '../../nutrition/nutrition_facts.dart';
import '../../nutrition/portion.dart';

const _goodColor = Color(0xFF2E7D32);

/// "What to watch / What's good / Worth knowing".
class InsightsCard extends StatelessWidget {
  const InsightsCard({super.key, required this.insights});

  final List<Insight> insights;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget group(String title, InsightKind kind, IconData icon, Color color) {
      final items = insights.where((i) => i.kind == kind).toList();
      if (items.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(color: color),
            ),
          ),
          for (final i in items)
            ListTile(
              key: Key('insight_${i.id}'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(icon, color: color),
              title: Text(
                i.title,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text('${i.detail}\n${i.reference}'),
              isThreeLine: true,
            ),
        ],
      );
    }

    if (insights.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            group(
              'What to watch',
              InsightKind.watch,
              Icons.warning_amber_rounded,
              theme.colorScheme.error,
            ),
            group(
              'What\'s good',
              InsightKind.good,
              Icons.check_circle_outline,
              _goodColor,
            ),
            group(
              'Worth knowing',
              InsightKind.info,
              Icons.info_outline,
              theme.colorScheme.outline,
            ),
          ],
        ),
      ),
    );
  }
}

/// "How much are you having?" — amounts and % of FSSAI daily reference.
class PortionCard extends StatefulWidget {
  const PortionCard({
    super.key,
    required this.facts,
    this.packSize,
    this.packUnit,
    this.invalid = const {},
  });

  final NutritionFacts facts;
  final double? packSize;
  final String? packUnit;
  final Set<Nutrient> invalid;

  @override
  State<PortionCard> createState() => _PortionCardState();
}

class _PortionCardState extends State<PortionCard> {
  late double _amount = widget.facts.servingSize ?? 100;
  final _custom = TextEditingController();

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  String get _unit =>
      widget.facts.servingUnit ??
      widget.packUnit ??
      (widget.facts.isLiquid ? 'ml' : 'g');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final serving = widget.facts.servingSize;
    final pack = widget.packSize;
    final lines = portionLines(widget.facts, _amount, invalid: widget.invalid);

    Widget choice(String key, String label, double amount) => ChoiceChip(
      key: Key('portion_$key'),
      label: Text(label),
      selected: _amount == amount,
      onSelected: (_) => setState(() {
        _amount = amount;
        _custom.clear();
      }),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (serving != null)
                  choice(
                    'serving',
                    '1 serving (${formatNumber(serving)} $_unit)',
                    serving,
                  ),
                if (pack != null && pack != serving)
                  choice(
                    'pack',
                    'Whole pack (${formatNumber(pack)} ${widget.packUnit ?? _unit})',
                    pack,
                  ),
                if (serving != 100 && pack != 100)
                  choice('100', '100 $_unit', 100),
                SizedBox(
                  width: 110,
                  child: TextField(
                    key: const Key('portion_custom'),
                    controller: _custom,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Other',
                      suffixText: _unit,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (t) {
                      final v = double.tryParse(t.replaceAll(',', '.'));
                      if (v != null && v > 0) setState(() => _amount = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (lines.isEmpty)
              const Text('No nutrition values to calculate with.')
            else
              for (final l in lines) _PortionRow(line: l),
            const SizedBox(height: 4),
            Text(
              '% of the daily reference FSSAI uses on labels: 2000 kcal, '
              '67 g fat, 22 g saturated fat, 2 g trans fat, 50 g added sugar, '
              '2000 mg sodium.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _PortionRow extends StatelessWidget {
  const _PortionRow({required this.line});

  final PortionLine line;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = line.nutrient;
    final amount = n == Nutrient.energyKcal
        ? '${line.amount.round()} kcal'
        : n == Nutrient.sodium
        ? '${line.amount.round()} mg'
        : '${formatNumber(line.amount, decimals: 1)} g';
    final pct = line.percentOfDaily;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(n.label)),
              Text('$amount${pct == null ? '' : ' · ${pct.round()}%'}'),
            ],
          ),
          if (pct != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: LinearProgressIndicator(
                value: (pct / 100).clamp(0, 1),
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
                color: pct >= 30
                    ? theme.colorScheme.error
                    : pct >= 15
                    ? const Color(0xFFEE8100)
                    : _goodColor,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
        ],
      ),
    );
  }
}

/// Allergens, additives and the full ingredient list.
class IngredientsSection extends StatelessWidget {
  const IngredientsSection({
    super.key,
    required this.analysis,
    required this.text,
  });

  final IngredientAnalysis analysis;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final a = analysis;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (a.allergens.isNotEmpty) ...[
          Text('Contains', style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final x in Allergen.values)
                if (a.allergens.contains(x))
                  Chip(
                    label: Text(x.label),
                    backgroundColor: theme.colorScheme.errorContainer,
                  ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (a.traces.isNotEmpty) ...[
          Text('May contain', style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final x in Allergen.values)
                if (a.traces.contains(x)) Chip(label: Text(x.label)),
            ],
          ),
          const SizedBox(height: 8),
        ],
        Text(
          'Allergens are found from the ingredient names and the label\'s '
          'statements. Always check the pack if you have an allergy.',
          style: theme.textTheme.bodySmall,
        ),
        if (a.sugarNames.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Sugars listed: ${a.sugarNames.join(', ')}',
            style: theme.textTheme.bodyMedium,
          ),
        ],
        if (a.additives.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Additives (${a.additives.length})',
            style: theme.textTheme.labelLarge,
          ),
          for (final m in a.additives)
            ListTile(
              key: Key('additive_${m.code}'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(m.additive?.name ?? 'Unknown additive'),
              subtitle: Text(
                [
                  m.ins,
                  ?m.function,
                  if (m.additive?.overexposureRisk == OverexposureRisk.high)
                    'EFSA intake caution',
                ].join(' · '),
              ),
            ),
        ],
        if (text != null && text!.trim().isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Full ingredient list'),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: SelectableText(text!),
              ),
              const SizedBox(height: 8),
            ],
          ),
      ],
    );
  }
}
