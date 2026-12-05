// Plain-language explanation built only from a GradeResult.
// Every sentence maps to a number in the result; nothing is invented.

import 'category.dart';
import 'grading.dart';
import 'nutriscore_2023.dart';
import 'validation.dart';

enum ExplanationKind { headline, negative, positive, info, warning }

class ExplanationLine {
  const ExplanationLine(this.kind, this.text, {this.component});

  final ExplanationKind kind;
  final String text;
  final ComponentId? component;

  @override
  String toString() => '${kind.name}: $text';
}

/// Formats a number with at most [decimals] decimals and no trailing zeros.
String formatNumber(double v, {int decimals = 2}) {
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  final s = v.toStringAsFixed(decimals);
  return s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

String _withUnit(double v, String unit) {
  if (unit.isEmpty) return formatNumber(v);
  if (unit == '%') return '${formatNumber(v)}%';
  return '${formatNumber(v)} $unit';
}

List<ExplanationLine> explainGrade(GradeResult r) {
  final lines = <ExplanationLine>[_headline(r)];
  final b = r.breakdown;

  if (b != null && r.status != GradeStatus.notApplicable) {
    final missingComponents = _missingComponents(r.missing);

    final negatives =
        b.components
            .where(
              (c) =>
                  c.negative &&
                  c.points > 0 &&
                  !missingComponents.contains(c.id),
            )
            .toList()
          ..sort((x, y) => y.points.compareTo(x.points));
    for (final c in negatives) {
      lines.add(
        ExplanationLine(
          ExplanationKind.negative,
          _negativeText(c),
          component: c.id,
        ),
      );
    }

    final positives =
        b.components
            .where(
              (c) =>
                  !c.negative &&
                  c.counted &&
                  c.points > 0 &&
                  !missingComponents.contains(c.id),
            )
            .toList()
          ..sort((x, y) => y.points.compareTo(x.points));
    for (final c in positives) {
      lines.add(
        ExplanationLine(
          ExplanationKind.positive,
          '${c.id.label} ${_withUnit(c.value!, c.id.unit)}: '
          '${c.points} of ${c.maxPoints} points in its favour.',
          component: c.id,
        ),
      );
    }

    final protein = b.component(ComponentId.protein);
    if (protein != null &&
        !protein.counted &&
        protein.points > 0 &&
        !missingComponents.contains(ComponentId.protein)) {
      lines.add(
        ExplanationLine(
          ExplanationKind.info,
          'Protein (${_withUnit(protein.value!, 'g')}) isn\'t counted: '
          'Nutri-Score ignores protein when the ${b.proteinReason}.',
          component: ComponentId.protein,
        ),
      );
    }
  }

  for (final note in r.notes) {
    lines.add(ExplanationLine(ExplanationKind.info, note));
  }
  for (final issue in r.issues) {
    lines.add(
      ExplanationLine(
        issue.severity == IssueSeverity.error
            ? ExplanationKind.warning
            : ExplanationKind.info,
        issue.message,
      ),
    );
  }
  return lines;
}

ExplanationLine _headline(GradeResult r) {
  final cat = r.category.category;
  final missing = r.missing.map((m) => m.label.toLowerCase()).join(', ');
  final text = switch (r.status) {
    GradeStatus.graded when r.missing.isEmpty =>
      'Grade ${r.grade!.letter}, scored as ${_article(cat)}.',
    GradeStatus.graded =>
      'Grade ${r.grade!.letter}, even though $missing '
          '${r.missing.length == 1 ? 'is' : 'are'} missing.',
    GradeStatus.range =>
      'Grade ${r.gradeLabel}: $missing '
          '${r.missing.length == 1 ? 'is' : 'are'} missing, so the exact '
          'grade can\'t be known.',
    GradeStatus.insufficientData =>
      'Not enough data to grade: $missing '
          '${r.missing.length == 1 ? 'is' : 'are'} missing.',
    GradeStatus.notApplicable =>
      'Nutri-Score doesn\'t grade this kind of product.',
  };
  return ExplanationLine(ExplanationKind.headline, text);
}

String _article(ScoringCategory c) => switch (c) {
  ScoringCategory.general => 'a general food',
  ScoringCategory.cheese => 'cheese',
  ScoringCategory.redMeat => 'a red meat product',
  ScoringCategory.fatsOilsNutsSeeds => 'a fat, oil, nut or seed product',
  ScoringCategory.beverage => 'a beverage',
  ScoringCategory.water => 'water',
  ScoringCategory.notApplicable => 'an ungraded product',
};

String _negativeText(NutriScoreComponent c) {
  if (c.id == ComponentId.nonNutritiveSweeteners) {
    return 'Contains non-nutritive sweeteners: ${c.points} points against it.';
  }
  final value = _withUnit(c.value!, c.id.unit);
  final base =
      '${c.id.label} $value: ${c.points} of ${c.maxPoints} points '
      'against it.';
  final t = c.nextThreshold;
  if (t == null) return base;
  final target = _withUnit(t, c.id.unit);
  return c.inclusive
      ? '$base Below $target would remove a point.'
      : '$base At or below $target would remove a point.';
}

Set<ComponentId> _missingComponents(List<RequiredInput> missing) => {
  for (final m in missing)
    ...switch (m) {
      RequiredInput.energy => [ComponentId.energy],
      RequiredInput.sugars => [ComponentId.sugars],
      RequiredInput.saturatedFat => [
        ComponentId.saturatedFat,
        ComponentId.energyFromSaturatedFat,
        ComponentId.saturatedFatRatio,
      ],
      RequiredInput.salt => [ComponentId.salt],
      RequiredInput.protein => [ComponentId.protein],
      RequiredInput.fat => [ComponentId.saturatedFatRatio],
    },
};
