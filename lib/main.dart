import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'acquisition/mlkit_label_scanner.dart';
import 'acquisition/off_client.dart';
import 'acquisition/off_contributor.dart';
import 'app/alternatives_service.dart';
import 'app/lookup_service.dart';
import 'data/memory_product_repository.dart';
import 'data/product_repository.dart';
import 'data/sqlite_product_repository.dart';
import 'ui/app.dart';
import 'ui/services.dart';

const appVersion = '0.5.0';

/// ML Kit text recognition runs on Android and iOS only.
bool get _canReadLabels =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Browsers have no SQLite: the web preview keeps data in memory only.
  final ProductRepository repository = kIsWeb
      ? MemoryProductRepository()
      : await SqliteProductRepository.open();
  final off = OffClient();
  runApp(
    FoodScannerApp(
      services: AppServices(
        repository: repository,
        lookup: LookupService(source: off, repository: repository),
        labelScanner: _canReadLabels ? MlKitLabelScanner() : null,
        alternatives: AlternativesService(repository: repository, search: off),
        // Debug builds share to the Open Food Facts test server.
        contributor: OffContributor.forBuild(
          release: kReleaseMode,
          appVersion: appVersion,
        ),
      ),
    ),
  );
}
