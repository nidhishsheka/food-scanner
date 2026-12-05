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
