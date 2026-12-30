import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:vendor_app/main.dart';
import 'package:vendor_app/models/models.dart';
import 'package:vendor_app/screens/dashboard_screen.dart';
import 'package:vendor_app/services/auth_service.dart';
import 'package:vendor_app/services/vendor_service.dart';

class _FakeVendorService extends VendorService {
  String? updatedStatus;

  @override
  List<Order> get orders => [
    Order.fromJson({
      'id': 'LP-2048',
      'status': 'picked_up',
      'total': 24.5,
      'updatedAt': '2026-10-16T19:32:10.971Z',
    }),
  ];

  @override
  Future<void> fetchDashboardSummary() async {}

  @override
  Future<void> fetchOrders() async {}

  @override
  Future<bool> updateOrderStatus(String orderId, String status) async {
    updatedStatus = status;
    return true;
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('signed-out vendors see the login screen', (tester) async {
    await tester.pumpWidget(const VendorApp());
    await tester.pumpAndSettle();

    expect(find.text('Vendor Login'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
  });

  testWidgets('vendors can review and update an order', (tester) async {
    final vendorService = _FakeVendorService();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthService()),
          ChangeNotifierProvider<VendorService>.value(value: vendorService),
        ],
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Order #LP-2048'), findsOneWidget);
    expect(find.text(r'Amount: $24.50'), findsOneWidget);

    await tester.tap(find.text('Delivered'));
    await tester.pumpAndSettle();
    expect(vendorService.updatedStatus, 'delivered');
    expect(find.text('Order updated'), findsOneWidget);
  });
}
