import 'package:material_ui/material_ui.dart';

/// Working name. Change it here and in pubspec.yaml once the name is final.
const String appTitle = 'Food Scanner';

class FoodScannerApp extends StatelessWidget {
  const FoodScannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appTitle,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2E7D32)),
      ),
      home: const HomeScreen(),
    );
  }
}

/// Placeholder until Milestone 2 adds the scanner.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(appTitle)),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Scanning arrives in Milestone 2.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
