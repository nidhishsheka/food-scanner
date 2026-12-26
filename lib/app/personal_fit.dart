import '../health/plan.dart';
import '../ingredients/analysis.dart';
import '../nutrition/normalize.dart';
import '../nutrition/validation.dart';
import '../nutrition/nutrient.dart';
import '../data/product_repository.dart';
import '../compare/compare.dart';

class CheckedFood {
  CheckedFood(this.product, Plan plan) {
    final o = product.observation;
    final facts = normalize(o.toNutritionInput());
    unit = facts.isLiquid ? 'ml' : 'g';
    final issues = validate(facts);
    final bad = invalidNutrients(issues);
    if (issues.any((i) => i.isError || i.code == 'salt_sodium_mismatch')) {
      warnings.add('Correct the label errors before estimating a portion.');
    }
    for (final e in facts.values.entries) {
      final v = e.value;
      if (!bad.contains(e.key) &&
          !v.isUnverifiedExtraction &&
          !bad.contains(v.derivedFrom) &&
          v.value.isFinite &&
          v.value >= 0) {
        values[e.key] = v.value;
      }
    }
    final text = o.ingredientsText ?? '';
    final a = analyzeIngredients(
      text,
      offAllergenTags: o.offAllergenTags,
      offTraceTags: o.offTraceTags,
    );
    for (final x in {...a.allergens, ...a.traces}) {
      if (plan.allergies.contains(x.name)) {
        warnings.add('Avoid · possible ${x.label} exposure, including traces.');
      }
    }
    for (final s
        in plan.avoid
            .split(',')
            .map((x) => x.trim().toLowerCase())
            .where((x) => x.isNotEmpty)) {
      if ('$text ${o.productName ?? ""}'.toLowerCase().contains(s)) {
        warnings.add('Avoid · label mentions “$s”.');
      }
    }
    if (plan.avoid.trim().isNotEmpty || plan.allergies.isNotEmpty) {
      if (text.trim().isEmpty) warnings.add('Missing ingredient list.');
      needsReview = true;
    }
  }
  final SavedProduct product;
  final values = <Nutrient, double>{};
  final warnings = <String>[];
  bool needsReview = false;
  late final String unit;
  Amounts portion(double size) => {
    for (final e in values.entries) e.key: e.value * size / 100,
  };
}

List<(CheckedFood, Fit)> swaps(
  CheckedFood base,
  Plan plan,
  List<HistoryEntry> history,
  Fit Function(CheckedFood) check, {
  Map<int, CheckedFood>? cache,
}) {
  final tag = mostSpecificCategory(base.product.observation.categoriesTags);
  if (tag == null || base.needsReview) return [];
  final current = check(base);
  if (current.blockers.isNotEmpty || current.caps.isEmpty) return [];
  final result = <(CheckedFood, Fit)>[];
  for (final e in history) {
    final p = e.product;
    if (p.productId == base.product.productId ||
        !p.observation.categoriesTags.contains(tag)) {
      continue;
    }
    final food =
        cache?.putIfAbsent(p.observationId, () => CheckedFood(p, plan)) ??
        CheckedFood(p, plan);
    if (food.unit != base.unit) continue;
    final fit = check(food);
    if (fit.blockers.isEmpty &&
        fit.pressure <= 1 &&
        fit.pressure < current.pressure) {
      result.add((food, fit));
    }
  }
  result.sort((a, b) => a.$2.pressure.compareTo(b.$2.pressure));
  return result.take(3).toList();
}
