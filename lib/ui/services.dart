import 'package:material_ui/material_ui.dart';

import '../app/lookup_service.dart';
import '../data/product_repository.dart';

/// Everything screens need, created once in main.dart (or a test).
class AppServices {
  const AppServices({required this.repository, required this.lookup});

  final ProductRepository repository;
  final LookupService lookup;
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
