import '../acquisition/label_entry.dart';
import '../acquisition/observation.dart';
import '../nutrition/category.dart';
import '../nutrition/grading.dart';

/// A product with the observation currently shown for it.
class SavedProduct {
  const SavedProduct({
    required this.productId,
    required this.observationId,
    required this.observation,
    this.barcode,
    this.categoryOverride,
  });

  final int productId;
  final int observationId;
  final String? barcode;
  final ScoringCategory? categoryOverride;
  final Observation observation;

  String get displayName =>
      observation.productName ?? barcode ?? 'Unnamed product';

  SavedProduct withCategoryOverride(ScoringCategory? c) => SavedProduct(
    productId: productId,
    observationId: observationId,
    observation: observation,
    barcode: barcode,
    categoryOverride: c,
  );
}

class HistoryEntry {
  const HistoryEntry({
    required this.product,
    required this.scannedAt,
    this.gradeLabel,
    this.scoreLabel,
  });

  final SavedProduct product;
  final DateTime scannedAt;

  /// 0–100 score shown at the time, e.g. "62" or "38–55".
  final String? scoreLabel;

  /// Grade shown at the time, e.g. "C" or "C–D". Null if never graded.
  final String? gradeLabel;
}

/// Local product storage. docs/DATABASE_SCHEMA.md.
abstract interface class ProductRepository {
  /// The product with its latest observation, or null.
  Future<SavedProduct?> findByBarcode(String barcode);

  /// Appends [observation] unless it is identical to the latest one.
  Future<SavedProduct> saveObservation(Observation observation);

  Future<SavedProduct> setCategoryOverride(
    SavedProduct product,
    ScoringCategory? category,
  );

  Future<void> saveScore(SavedProduct product, GradeResult result);

  Future<void> recordScan(SavedProduct product);

  /// Stores what a label reader got wrong, for measuring and improving it.
  /// Local only; never uploaded.
  Future<void> saveCorrections(
    SavedProduct product,
    List<FieldCorrection> corrections,
  );

  /// Most recent first, one entry per product.
  Future<List<HistoryEntry>> history({int limit = 50});
}
