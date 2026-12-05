import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import 'acquisition/off_client.dart';
import 'app/lookup_service.dart';
import 'data/memory_product_repository.dart';
import 'data/product_repository.dart';
import 'data/sqlite_product_repository.dart';
import 'ui/app.dart';
import 'ui/services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Browsers have no SQLite: the web preview keeps data in memory only.
  final ProductRepository repository = kIsWeb
      ? MemoryProductRepository()
      : await SqliteProductRepository.open();
  runApp(
    FoodScannerApp(
      services: AppServices(
        repository: repository,
        lookup: LookupService(source: OffClient(), repository: repository),
      ),
    ),
  );
}
