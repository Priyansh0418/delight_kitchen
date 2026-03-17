import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:delight_kitchen/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Verify Login Page and Debug Navigation', (
    WidgetTester tester,
  ) async {
    app.main();
    await tester.pumpAndSettle();

    // 1. Verify we are on Login Page (or Splash -> Login)
    // Wait for splash to finish (2 seconds) + extra buffer
    await tester.pumpAndSettle(const Duration(seconds: 4));

    expect(find.text('Delight Kitchen'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);

    // 2. Find and Tap "Customer" Debug Button
    final customerButton = find.text('Customer');
    if (customerButton.evaluate().isEmpty) {
      // Try scrolling down to find it
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -500),
      );
      await tester.pumpAndSettle();
    }

    expect(customerButton, findsOneWidget);
    await tester.tap(customerButton);
    await tester.pumpAndSettle();

    // 3. Verify we are on Customer Home Page
    // Look for text unique to Customer Home
    expect(find.text('Good Morning,'), findsOneWidget);
    // Or "Your Next Meal"
  });
}
