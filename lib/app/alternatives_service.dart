// Finds better options in the same category: products the user has
// scanned, plus Open Food Facts' best-graded products in the same specific
// category in India. Every candidate is graded with our own scorer.
// Pure Dart.

import '../acquisition/observation.dart';
import '../acquisition/product_source.dart';
import '../compare/compare.dart';
import '../data/product_repository.dart';
import '../nutrition/category.dart';
import '../nutrition/grading.dart';
import '../nutrition/normalize.dart';

class AlternativesResult {
  const AlternativesResult({
    required this.current,
    required this.items,
    required this.considered,
    this.categoryTag,
    this.notice,
  });

  final GradeResult current;
  final List<Alternative<Observation>> items;

  /// How many products were graded to find them.
  final int considered;

  /// The Open Food Facts category searched, e.g. `en:biscuits`.
  final String? categoryTag;

  /// Why the search was limited, when it was.
  final String? notice;

  String? get categoryLabel {
    final tag = categoryTag;
    return tag == null ? null : categoryTagLabel(tag);
  }
}

/// `en:biscuits-and-crackers` → "Biscuits and crackers".
String categoryTagLabel(String tag) {
  final words = tag
      .replaceFirst(RegExp(r'^[a-z]{2}:'), '')
      .replaceAll('-', ' ');
  return words.isEmpty ? tag : '${words[0].toUpperCase()}${words.substring(1)}';
}

GradeResult gradeObservation(Observation o, {ScoringCategory? override}) {
  final facts = normalize(o.toNutritionInput());
  return gradeProduct(
    facts,
    decideCategory(
      userOverride: override,
      offTags: o.categoriesTags,
      productName: o.productName,
      liquid: facts.isLiquid,
    ),
  );
}

class AlternativesService {
  const AlternativesService({required this.repository, this.search});

  final ProductRepository repository;

  /// Null where there is no online search (tests, or offline builds).
  final ProductSearch? search;

  Future<AlternativesResult> find(SavedProduct product) async {
    final o = product.observation;
    final current = gradeObservation(o, override: product.categoryOverride);
    final tag = mostSpecificCategory(o.categoriesTags);
    final candidates = <String, Alternative<Observation>>{};
    String key(Observation x) => x.barcode ?? '${x.productName}|${x.brand}';

    // Products the user has scanned.
    for (final h in await repository.history(limit: 500)) {
      if (h.product.productId == product.productId) continue;
      final x = h.product.observation;
      final g = gradeObservation(x, override: h.product.categoryOverride);
      final sameKind = tag != null
          ? x.categoriesTags.contains(tag)
          : g.category.category == current.category.category;
      if (sameKind) candidates[key(x)] = Alternative(x, g);
    }

    // Open Food Facts.
    String? notice;
    final s = search;
    if (tag == null) {
      notice =
          'This product has no Open Food Facts category, so only products '
          'you\'ve scanned are compared.';
    } else if (s != null) {
      switch (await s.searchCategory(tag)) {
        case SearchFound(:final products):
          for (final x in products) {
            if (x.barcode != null && x.barcode == o.barcode) continue;
            candidates.putIfAbsent(
              key(x),
              () => Alternative(x, gradeObservation(x)),
            );
          }
        case SearchFailed(:final offline, :final message):
          notice = offline
              ? 'You\'re offline, so only products you\'ve scanned are compared.'
              : '$message Only products you\'ve scanned are compared.';
      }
    }

    return AlternativesResult(
      current: current,
      items: rankAlternatives(current, candidates.values.toList()),
      considered: candidates.length,
      categoryTag: tag,
      notice: notice,
    );
  }
}
