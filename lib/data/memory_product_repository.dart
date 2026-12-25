import '../acquisition/label_entry.dart';
import '../acquisition/observation.dart';
import '../nutrition/category.dart';
import '../nutrition/grading.dart';
import 'product_repository.dart';

/// In-memory [ProductRepository] for tests and previews.
class MemoryProductRepository implements ProductRepository {
  MemoryProductRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final _products = <int, ({String? barcode, ScoringCategory? override})>{};
  final _observations = <int, ({int productId, Observation observation})>{};
  final _scores = <int, GradeResult>{};
  final _scans = <({int productId, int observationId, DateTime at})>[];
  var _nextId = 1;

  /// Corrections saved per observation id, for tests.
  final corrections = <int, List<FieldCorrection>>{};

  /// All observations ever saved, for tests.
  int get observationCount => _observations.length;

  SavedProduct? _latest(int productId) {
    final entries = _observations.entries
        .where((e) => e.value.productId == productId)
        .toList();
    if (entries.isEmpty) return null;
    final last = entries.last;
    final p = _products[productId]!;
    return SavedProduct(
      productId: productId,
      observationId: last.key,
      observation: last.value.observation,
      barcode: p.barcode,
      categoryOverride: p.override,
    );
  }

  @override
  Future<SavedProduct?> findByBarcode(String barcode) async {
    for (final e in _products.entries) {
      if (e.value.barcode == barcode) return _latest(e.key);
    }
    return null;
  }

  @override
  Future<SavedProduct> saveObservation(Observation observation) async {
    final barcode = observation.barcode;
    int? productId;
    if (barcode != null) {
      for (final e in _products.entries) {
        if (e.value.barcode == barcode) productId = e.key;
      }
    }
    productId ??= () {
      final id = _nextId++;
      _products[id] = (barcode: barcode, override: null);
      return id;
    }();

    final latest = _latest(productId);
    if (latest != null &&
        latest.observation.fingerprint == observation.fingerprint) {
      return latest;
    }
    _observations[_nextId++] = (productId: productId, observation: observation);
    return _latest(productId)!;
  }

  @override
  Future<SavedProduct> setCategoryOverride(
    SavedProduct product,
    ScoringCategory? category,
  ) async {
    final p = _products[product.productId]!;
    _products[product.productId] = (barcode: p.barcode, override: category);
    return product.withCategoryOverride(category);
  }

  @override
  Future<void> saveScore(SavedProduct product, GradeResult result) async {
    _scores[product.observationId] = result;
  }

  @override
  Future<void> recordScan(SavedProduct product) async {
    _scans.add((
      productId: product.productId,
      observationId: product.observationId,
      at: _clock(),
    ));
  }

  @override
  Future<void> saveCorrections(
    SavedProduct product,
    List<FieldCorrection> corrections,
  ) async {
    if (corrections.isEmpty) return;
    this.corrections
        .putIfAbsent(product.observationId, () => [])
        .addAll(corrections);
  }

  @override
  Future<List<HistoryEntry>> history({int limit = 50}) async {
    final seen = <int>{};
    final out = <HistoryEntry>[];
    for (final s in _scans.reversed) {
      if (!seen.add(s.productId)) continue;
      final product = _latest(s.productId)!;
      out.add(
        HistoryEntry(
          product: product,
          scannedAt: s.at,
          gradeLabel: _scores[product.observationId]?.gradeLabel,
          scoreLabel: _scores[product.observationId]?.score100Label,
        ),
      );
      if (out.length >= limit) break;
    }
    return out;
  }
}
