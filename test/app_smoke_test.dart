import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/ui/app.dart';

import 'ui/ui_test_helpers.dart';

void main() {
  testWidgets('app starts on the home screen', (tester) async {
    await tester.pumpWidget(FoodScannerApp(services: testServices()));
    await tester.pumpAndSettle();

    expect(find.text(appTitle), findsOneWidget);
    expect(find.text('Scan a barcode'), findsOneWidget);
    expect(find.text('Look up'), findsOneWidget);
    expect(
      find.textContaining('Products you scan will appear here'),
      findsOneWidget,
    );
  });
}
