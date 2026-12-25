import 'package:material_ui/material_ui.dart';

import '../../nutrition/category.dart';
import '../../nutrition/explain.dart';
import '../../nutrition/grading.dart';
import '../../nutrition/india_flags.dart';
import '../../nutrition/nutrient.dart';
import '../../nutrition/nutrition_facts.dart';
import 'grade_badge.dart';

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

/// Grade, status, confidence and the category it was scored as.
class GradeCard extends StatelessWidget {
  const GradeCard({
    super.key,
    required this.result,
    required this.onChangeCategory,
  });

  final GradeResult result;
  final VoidCallback onChangeCategory;

  String get _title => switch (result.status) {
    GradeStatus.graded => 'Grade ${result.gradeLabel}',
    GradeStatus.range => 'Grade ${result.gradeLabel}',
    GradeStatus.insufficientData => 'Not enough data',
    GradeStatus.notApplicable => 'Not graded',
  };

  String get _subtitle {
    final missing = result.missing.map((m) => m.label.toLowerCase()).join(', ');
    return switch (result.status) {
      GradeStatus.graded when result.score != null =>
        'Nutri-Score 2023 algorithm · ${result.score} points',
      GradeStatus.graded => 'Certain even without: $missing',
      GradeStatus.range => 'Exact grade unknown. Missing: $missing',
      GradeStatus.insufficientData => 'Missing: $missing',
      GradeStatus.notApplicable =>
        'Nutri-Score doesn\'t cover this kind of product.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cat = result.category;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GradeBadge.forResult(result),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (result.score100Label != null)
                        Text(
                          outOf100(result.score100Label)!,
                          key: const Key('score100'),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      Text(_title, style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 4),
                      Text(_subtitle, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(
                  avatar: Icon(_confidenceIcon(result.confidence), size: 18),
                  label: Text(
                    'Data confidence: ${_confidenceLabel(result.confidence)}',
                  ),
                ),
                ActionChip(
                  key: const Key('changeCategory'),
                  avatar: const Icon(Icons.edit_outlined, size: 18),
                  label: Text('Scored as: ${cat.category.label}'),
                  onPressed: onChangeCategory,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(cat.explanation, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

String _confidenceLabel(Confidence c) => switch (c) {
  Confidence.high => 'High',
  Confidence.medium => 'Medium',
  Confidence.low => 'Low',
};

IconData _confidenceIcon(Confidence c) => switch (c) {
  Confidence.high => Icons.verified_outlined,
  Confidence.medium => Icons.info_outline,
  Confidence.low => Icons.warning_amber_outlined,
};

/// "Why this grade": every line comes from the scoring result.
class ExplanationList extends StatelessWidget {
  const ExplanationList({super.key, required this.lines});

  final List<ExplanationLine> lines;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        for (final line in lines)
          if (line.kind != ExplanationKind.headline)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: switch (line.kind) {
                ExplanationKind.negative => Icon(
                  Icons.remove_circle_outline,
                  color: scheme.error,
                ),
                ExplanationKind.positive => const Icon(
                  Icons.add_circle_outline,
                  color: Color(0xFF2E7D32),
                ),
                ExplanationKind.warning => Icon(
                  Icons.warning_amber_outlined,
                  color: scheme.error,
                ),
                _ => Icon(Icons.info_outline, color: scheme.outline),
              },
              title: Text(line.text),
            ),
      ],
    );
  }
}

class IndiaFlagsCard extends StatelessWidget {
  const IndiaFlagsCard({super.key, required this.flags});

  final List<IndiaFlag> flags;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final f in flags)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              f.exceeded
                  ? Icons.warning_amber_rounded
                  : f.declared
                  ? Icons.check_circle_outline
                  : Icons.help_outline,
              color: f.exceeded
                  ? theme.colorScheme.error
                  : theme.colorScheme.outline,
            ),
            title: Text(
              f.exceeded
                  ? f.id.label
                  : f.declared
                  ? '${f.id.nutrientLabel} within reference level'
                  : '${f.id.nutrientLabel} not declared',
            ),
            subtitle: Text(
              f.declared
                  ? '${formatNumber(f.value!)} ${f.id.unit} ${f.per} · '
                        'reference level ${formatNumber(f.threshold, decimals: 3)} '
                        '${f.id.unit}'
                  : 'The label doesn\'t give this value.',
            ),
          ),
        Text(
          'Provisional: $indiaFlagsSourceLabel. India\'s official '
          'front-of-pack thresholds are not final yet, so this is not an '
          'FSSAI warning.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

const _tableRows = [
  Nutrient.energyKcal,
  Nutrient.fat,
  Nutrient.saturatedFat,
  Nutrient.transFat,
  Nutrient.carbohydrates,
  Nutrient.sugars,
  Nutrient.addedSugars,
  Nutrient.fibre,
  Nutrient.protein,
  Nutrient.salt,
  Nutrient.sodium,
];

/// Per 100 and per serving, with calculated values marked.
class NutritionTable extends StatelessWidget {
  const NutritionTable({super.key, required this.facts});

  final NutritionFacts facts;

  String _cell(Nutrient n, double? v) {
    if (v == null) return '—';
    if (n == Nutrient.energyKcal) {
      final kj = facts[Nutrient.energyKj];
      final ratio = kj == null || facts[n] == null || facts[n] == 0
          ? null
          : kj / facts[n]!;
      final kjText = ratio == null ? '' : ' (${(v * ratio).round()} kJ)';
      return '${v.round()} kcal$kjText';
    }
    return '${formatNumber(v)} ${n.unit}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final serving = facts.servingSize;
    final hasServing = serving != null;
    final derived = _tableRows.any((n) => facts.values[n]?.derivedFrom != null);

    TableRow row(List<String> cells, {bool header = false}) => TableRow(
      decoration: header
          ? BoxDecoration(color: theme.colorScheme.surfaceContainerHighest)
          : null,
      children: [
        for (final c in cells)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: Text(
              c,
              style: header
                  ? theme.textTheme.labelLarge
                  : theme.textTheme.bodyMedium,
            ),
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Table(
          columnWidths: const {0: FlexColumnWidth(1.3)},
          border: TableBorder(
            horizontalInside: BorderSide(color: theme.dividerColor),
          ),
          children: [
            row([
              'Nutrient',
              facts.basis.label,
              if (hasServing)
                'Per serving (${formatNumber(serving)} ${facts.servingUnit ?? 'g'})',
            ], header: true),
            for (final n in _tableRows)
              if (facts.has(n))
                row([
                  '${n.label}${facts.values[n]!.derivedFrom != null ? ' *' : ''}',
                  _cell(n, facts[n]),
                  if (hasServing) _cell(n, facts.perServing(n)),
                ]),
          ],
        ),
        if (derived)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '* Calculated from another value on the label '
              '(salt = sodium × 2.5; 1 kcal = 4.184 kJ).',
              style: theme.textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

/// Lets the user pick the scoring category, or go back to the automatic one.
Future<ScoringCategory?> showCategoryPicker(
  BuildContext context, {
  required ScoringCategory current,
  required void Function(ScoringCategory? choice) onChosen,
}) => showModalBottomSheet<ScoringCategory>(
  context: context,
  showDragHandle: true,
  builder: (context) => SafeArea(
    child: ListView(
      shrinkWrap: true,
      children: [
        const ListTile(
          title: Text('What kind of product is this?'),
          subtitle: Text(
            'Different rules apply to drinks, cheese, fats and oils.',
          ),
        ),
        for (final c in ScoringCategory.values)
          ListTile(
            title: Text(c.label),
            trailing: c == current ? const Icon(Icons.check) : null,
            onTap: () {
              Navigator.of(context).pop();
              onChosen(c);
            },
          ),
        ListTile(
          leading: const Icon(Icons.restart_alt),
          title: const Text('Use the automatic category'),
          onTap: () {
            Navigator.of(context).pop();
            onChosen(null);
          },
        ),
      ],
    ),
  ),
);
