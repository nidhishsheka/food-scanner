import 'observation.dart';

/// Result of looking a barcode up in a product source.
sealed class LookupResult {
  const LookupResult();
}

class LookupFound extends LookupResult {
  const LookupFound(this.observation);
  final Observation observation;
}

class LookupNotFound extends LookupResult {
  const LookupNotFound();
}

class LookupFailed extends LookupResult {
  const LookupFailed(this.message, {this.offline = false});
  final String message;

  /// True when the device seems to have no connection.
  final bool offline;
}

/// Anything that can turn a barcode into an [Observation].
abstract interface class ProductSource {
  Future<LookupResult> lookup(String barcode);
}

/// Result of searching products in a category.
sealed class SearchResult {
  const SearchResult();
}

class SearchFound extends SearchResult {
  const SearchFound(this.products, {required this.total});
  final List<Observation> products;

  /// How many products the source has in the category in total.
  final int total;
}

class SearchFailed extends SearchResult {
  const SearchFailed(this.message, {this.offline = false});
  final String message;
  final bool offline;
}

/// Anything that can list products in a category.
abstract interface class ProductSearch {
  /// Best-graded products in [categoryTag] (e.g. `en:biscuits`) sold in
  /// India, best first.
  Future<SearchResult> searchCategory(String categoryTag);
}
