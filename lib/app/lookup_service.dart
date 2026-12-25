// The barcode → result flow, docs/ARCHITECTURE.md "Data flow".
// Pure Dart: no Flutter, so it can be tested without a device.

import '../acquisition/barcode.dart';
import '../acquisition/observation.dart';
import '../acquisition/product_source.dart';
import '../data/product_repository.dart';
import '../nutrition/normalize.dart';
import '../nutrition/nutrient.dart';

const _gradeNutrients = [
  Nutrient.energyKj,
  Nutrient.sugars,
  Nutrient.saturatedFat,
  Nutrient.salt,
  Nutrient.protein,
];

/// How many of the values the grade needs are known.
int gradeCompleteness(Observation o) {
  final facts = normalize(o.toNutritionInput());
  return _gradeNutrients.where(facts.has).length;
}

sealed class LookupOutcome {
  const LookupOutcome();
}

/// A product to show. [fromCache] is true when it came from local storage
/// because the network wasn't available.
class LookupReady extends LookupOutcome {
  const LookupReady(this.product, {this.fromCache = false, this.message});
  final SavedProduct product;
  final bool fromCache;

  /// Why the cached copy is shown, when [fromCache] is true.
  final String? message;
}

class LookupInvalidBarcode extends LookupOutcome {
  const LookupInvalidBarcode(this.input);
  final String input;
}

class LookupProductNotFound extends LookupOutcome {
  const LookupProductNotFound(this.barcode);
  final String barcode;
}

class LookupError extends LookupOutcome {
  const LookupError(this.message, {required this.offline});
  final String message;
  final bool offline;
}

class LookupService {
  const LookupService({required this.source, required this.repository});

  final ProductSource source;
  final ProductRepository repository;

  Future<LookupOutcome> lookup(String input) async {
    final code = normalizeBarcode(input);
    if (!isValidGtin(code)) return LookupInvalidBarcode(input);

    final cached = await repository.findByBarcode(code);
    final result = await source.lookup(code);

    switch (result) {
      case LookupFound(:final observation):
        // A label the user added because Open Food Facts lacked values
        // stays in use until Open Food Facts has at least as much.
        if (cached != null &&
            cached.observation.source != ValueSource.off &&
            gradeCompleteness(cached.observation) >
                gradeCompleteness(observation)) {
          await repository.recordScan(cached);
          return LookupReady(cached);
        }
        final saved = await repository.saveObservation(observation);
        await repository.recordScan(saved);
        return LookupReady(saved);

      case LookupNotFound():
        if (cached != null && cached.observation.source != ValueSource.off) {
          // A label the user entered: Open Food Facts never had it.
          await repository.recordScan(cached);
          return LookupReady(cached);
        }
        if (cached != null) {
          await repository.recordScan(cached);
          return LookupReady(
            cached,
            fromCache: true,
            message:
                'No longer found on Open Food Facts; showing your saved copy.',
          );
        }
        return LookupProductNotFound(code);

      case LookupFailed(:final message, :final offline):
        if (cached != null) {
          await repository.recordScan(cached);
          return LookupReady(
            cached,
            fromCache: true,
            message: offline
                ? 'You\'re offline; showing your saved copy.'
                : '$message Showing your saved copy.',
          );
        }
        return LookupError(
          offline
              ? 'You\'re offline and this product isn\'t saved yet.'
              : message,
          offline: offline,
        );
    }
  }
}
