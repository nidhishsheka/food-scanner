import 'package:material_ui/material_ui.dart';

import 'home_screen.dart';
import 'services.dart';

/// Lets screens know when they become visible again (see HomeScreen).
final routeObserver = RouteObserver<ModalRoute<void>>();

/// Working name. Change it here and in pubspec.yaml once the name is final.
const String appTitle = 'Food Scanner';

class FoodScannerApp extends StatelessWidget {
  const FoodScannerApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return Services(
      services: services,
      child: MaterialApp(
        title: appTitle,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2E7D32)),
        ),
        darkTheme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF2E7D32),
            brightness: Brightness.dark,
          ),
        ),
        navigatorObservers: [routeObserver],
        home: const HomeScreen(),
      ),
    );
  }
}
