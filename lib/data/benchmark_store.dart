import '../acquisition/benchmark.dart';

/// Keeps benchmark records captured in the app until they're exported.
abstract interface class BenchmarkStore {
  /// Whether confirming a label also records it for the benchmark.
  Future<bool> enabled();
  Future<void> setEnabled(bool on);

  /// Saves [record]; photos are copied as the names in `record.photos`.
  Future<void> save(
    BenchmarkRecord record, {
    Map<String, String> photoPaths = const {},
  });

  Future<int> count();

  /// Files to share: one JSON file with every record, then the photos.
  Future<List<String>> exportFiles();

  Future<void> clear();
}

/// For tests and the web preview.
class MemoryBenchmarkStore implements BenchmarkStore {
  bool on = false;
  final records = <BenchmarkRecord>[];

  @override
  Future<bool> enabled() async => on;

  @override
  Future<void> setEnabled(bool on) async => this.on = on;

  @override
  Future<void> save(
    BenchmarkRecord record, {
    Map<String, String> photoPaths = const {},
  }) async {
    records
      ..removeWhere((r) => r.id == record.id)
      ..add(record);
  }

  @override
  Future<int> count() async => records.length;

  @override
  Future<List<String>> exportFiles() async => const [];

  @override
  Future<void> clear() async => records.clear();
}
