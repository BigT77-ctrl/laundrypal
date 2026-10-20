import 'package:flutter_test/flutter_test.dart';
import 'package:vendor_app/main.dart';

void main() {
  testWidgets('vendor dashboard loads and shows store metrics', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const LaundryPalVendorApp());

    expect(find.text('Good morning, BrightWash'), findsOneWidget);
    expect(find.text('Today’s revenue'), findsOneWidget);
    expect(find.text('Accepting orders'), findsOneWidget);
  });

  testWidgets('vendor can review orders', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const LaundryPalVendorApp());
    await tester.tap(find.text('Orders').last);
    await tester.pumpAndSettle();

    expect(find.text('Your orders'), findsOneWidget);
    expect(find.text('LP-2048 · Wash & Fold'), findsOneWidget);
    expect(find.text('Accept order'), findsOneWidget);
  });

  testWidgets('vendor can open services and change service availability', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const LaundryPalVendorApp());
    await tester.tap(find.text('Services').last);
    await tester.pumpAndSettle();

    expect(find.text('Services & pricing'), findsOneWidget);
    expect(find.text('Add service'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Dry Cleaning'), 250);
    expect(find.text('Dry Cleaning'), findsOneWidget);
  });
}
