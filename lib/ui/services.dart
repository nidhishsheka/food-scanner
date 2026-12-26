import '../data/plan_store.dart';
import 'package:material_ui/material_ui.dart';

import '../acquisition/label_scanner.dart';
import '../acquisition/off_contributor.dart';
import '../app/alternatives_service.dart';
import '../app/lookup_service.dart';
import '../data/product_repository.dart';
import '../data/benchmark_store.dart';
import 'ai_controller.dart';

/// Everything screens need, created once in main.dart (or a test).
class AppServices {
  const AppServices({
    required this.repository,
    required this.lookup,
    this.labelScanner,
    this.alternatives,
    this.contributor,
    this.ai,
    this.benchmark,
    this.planStore,
    this.appVersion = '0.0.0',
  });

  final ProductRepository repository;
  final LookupService lookup;

  /// Null where photo reading isn't available (web, desktop).
  final LabelScanner? labelScanner;

  /// Null hides "Better options".
  final AlternativesService? alternatives;

  /// Null hides "Share with Open Food Facts".
  final Contributor? contributor;

  /// Optional AI explanations. Null hides them entirely.
  final AiController? ai;

  /// Benchmark capture; null where photos can't be stored (web).
  final BenchmarkStore? benchmark;
  final PlanStore? planStore;

  final String appVersion;
}

/// Makes [AppServices] available below it in the widget tree.
class Services extends InheritedWidget {
  const Services({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) {
    final widget = context.dependOnInheritedWidgetOfExactType<Services>();
    assert(widget != null, 'No Services above this widget.');
    return widget!.services;
  }

  @override
  bool updateShouldNotify(Services oldWidget) => services != oldWidget.services;
}
