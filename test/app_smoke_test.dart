import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/ui/app.dart';

void main() {
  testWidgets('app starts and shows the home screen', (tester) async {
    await tester.pumpWidget(const FoodScannerApp());

    expect(find.text(appTitle), findsOneWidget);
    expect(find.text('Scanning arrives in Milestone 2.'), findsOneWidget);
  });
}
