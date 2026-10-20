import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_dashboard/main.dart';

void main() {
  testWidgets('admin dashboard displays its loading state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const LaundryPalAdminApp());

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
