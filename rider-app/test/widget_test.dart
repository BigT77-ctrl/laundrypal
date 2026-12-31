import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:rider_app/main.dart';

void main() {
  const secureStorageChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );

  String? savedSession;

  setUp(() {
    savedSession = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, (call) async {
          if (call.method == 'read') return savedSession;
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, null);
  });

  testWidgets('driver sign-in is required before viewing tasks', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const LaundryPalRiderApp());
    await tester.pump();

    expect(find.text('Driver sign in'), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);
  });

  testWidgets('riders can accept an available delivery', (tester) async {
    savedSession = jsonEncode({'email': 'r@example.com', 'accessToken': 'token'});
    var accepted = false;
    final client = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer token');
      if (request.url.path == '/rider/orders/LP-1/accept') accepted = true;
      final order = {
        'id': 'LP-1',
        'riderId': accepted ? 1 : null,
        'customer': accepted ? 'Ada Obi' : null,
        'address': '1 Test St',
        'laundry': 'Suds',
        'service': 'Wash & Fold',
        'status': 'ready',
        'fee': 1500,
      };
      return http.Response(
        jsonEncode({
          'rider': 'Tunde Ade',
          'fee': 1500,
          'available': [if (!accepted) order],
          'active': [if (accepted) order],
          'delivered': [],
          'earnedToday': 0,
          'earnedThisWeek': 0,
        }),
        200,
      );
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(const LaundryPalRiderApp());
      await tester.pumpAndSettle();
      expect(find.textContaining('Tunde'), findsOneWidget);
      expect(find.text('You earn NGN 1,500.00'), findsOneWidget);

      await tester.ensureVisible(find.text('Accept delivery'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accept delivery'));
      await tester.pumpAndSettle();
      expect(accepted, isTrue);
      expect(find.text('Ada Obi'), findsOneWidget);
      expect(find.text('Mark collected'), findsOneWidget);
    }, () => client);
  });
}
