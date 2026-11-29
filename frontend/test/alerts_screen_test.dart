import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/alert.dart';
import 'package:frontend/models/alert_counts.dart';
import 'package:frontend/models/page_response.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/providers/alerts_provider.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/screens/alerts_screen.dart';
import 'package:frontend/services/alert_api_service.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

const _documentAlert = AlertItem(
  id: 'DOCUMENT-11',
  type: 'DOCUMENT',
  sourceId: 11,
  title: 'INS-2026-0001',
  subtitle: 'INSURANCE',
  documentType: 'INSURANCE',
  expiryDate: '2026-12-10',
  expiryStatus: 'EXPIRED',
  fileName: 'insurance.pdf',
  fileSize: 204800,
  contentType: 'application/pdf',
  fileUrl: 'https://example.com/insurance.pdf',
  vehicleId: 3,
  vehicleNumber: 'DHAKA-METRO-GA-11-2233',
);

const _licenseAlert = AlertItem(
  id: 'DRIVER_LICENSE-5',
  type: 'DRIVER_LICENSE',
  sourceId: 5,
  title: 'Rahim Uddin',
  subtitle: 'DL-12345',
  licenseNumber: 'DL-12345',
  verificationStatus: 'VERIFIED',
  expiryDate: '2026-12-15',
  expiryStatus: 'EXPIRING_SOON',
  fileName: 'license.pdf',
  contentType: 'application/pdf',
  fileUrl: 'https://example.com/license.pdf',
  driverId: 5,
  driverName: 'Rahim Uddin',
  vehicleId: 9,
  vehicleNumber: 'DHAKA-METRO-GA-11-2233',
);

class _FakeAlertApiService extends AlertApiService {
  final List<AlertItem> alerts;
  final List<Map<String, String?>> calls = [];

  _FakeAlertApiService(this.alerts)
      : super(client: MockClient((_) async => http.Response('[]', 200)));

  @override
  Future<PageResponse<AlertItem>> getAlerts({
    String? status,
    String? type,
    String? q,
    int page = 0,
    int size = 10,
    String sort = 'expiryDate,asc',
  }) async {
    calls.add({
      'status': status,
      'type': type,
      'q': q,
      'page': '$page',
      'size': '$size',
      'sort': sort,
    });

    final filtered = type == null || type == 'ALL'
        ? alerts
        : alerts.where((alert) => alert.type == type).toList();

    return PageResponse<AlertItem>(
      content: filtered,
      page: page,
      size: size,
      totalElements: filtered.length,
      totalPages: 1,
      first: true,
      last: true,
    );
  }

  @override
  Future<AlertCounts> getAlertCounts() async => AlertCounts(
        expiringSoon: alerts
            .where((alert) => alert.expiryStatus == 'EXPIRING_SOON')
            .length,
        expired: alerts.where((alert) => alert.expiryStatus == 'EXPIRED').length,
      );
}

void main() {
  group('AlertApiService', () {
    test('getAlerts sends unified filters and parses alert rows', () async {
      http.Request? capturedRequest;
      final client = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 'DRIVER_LICENSE-5',
                'type': 'DRIVER_LICENSE',
                'sourceId': 5,
                'title': 'Rahim Uddin',
                'licenseNumber': 'DL-12345',
                'expiryDate': '2026-12-15',
                'expiryStatus': 'EXPIRING_SOON',
                'driverId': 5,
              }
            ],
            'page': 0,
            'size': 10,
            'totalElements': 1,
            'totalPages': 1,
            'first': true,
            'last': true,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final service = AlertApiService(
        client: client,
        baseUrl: 'http://test-server',
      );

      final page = await service.getAlerts(
        status: 'EXPIRING_SOON',
        type: 'DRIVER_LICENSE',
        q: 'rahim',
        page: 1,
        size: 25,
      );

      expect(capturedRequest!.url.path, '/api/alerts');
      expect(capturedRequest!.url.queryParameters['status'], 'EXPIRING_SOON');
      expect(capturedRequest!.url.queryParameters['type'], 'DRIVER_LICENSE');
      expect(capturedRequest!.url.queryParameters['q'], 'rahim');
      expect(capturedRequest!.url.queryParameters['page'], '1');
      expect(page.content.single.driverName, isNull);
      expect(page.content.single.licenseNumber, 'DL-12345');
      expect(page.content.single.expiryStatus, 'EXPIRING_SOON');
    });

    test('getAlertCounts parses the sidebar badge totals', () async {
      http.Request? capturedRequest;
      final client = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          '{"expiringSoon":7,"expired":2}',
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final service = AlertApiService(
        client: client,
        baseUrl: 'http://test-server',
      );

      final counts = await service.getAlertCounts();

      expect(capturedRequest!.url.path, '/api/alerts/counts');
      expect(counts.expiringSoon, 7);
      expect(counts.expired, 2);
    });
  });

  group('AlertsScreen', () {
    testWidgets('shows document and driver license alerts in one queue', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final api = _FakeAlertApiService([_documentAlert, _licenseAlert]);
      await tester.pumpWidget(_buildTestApp(api));
      await tester.pumpAndSettle();

      expect(find.text('Compliance Alerts'), findsOneWidget);
      expect(find.text('INS-2026-0001'), findsOneWidget);
      expect(find.text('Rahim Uddin'), findsWidgets);
      expect(find.text('DL-12345'), findsOneWidget);
      expect(find.text('EXPIRING SOON'), findsOneWidget);
      expect(api.calls.first['status'], 'EXPIRING_SOON');
      expect(api.calls.first['type'], isNull);
    });

    testWidgets('desktop table fills the available width on wide screens', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final api = _FakeAlertApiService([_documentAlert]);
      await tester.pumpWidget(_buildTestApp(api));
      await tester.pumpAndSettle();

      final viewport = tester.getSize(
        find.byKey(const Key('alerts-table-viewport')),
      );
      final table = tester.getSize(
        find.byKey(const Key('alerts-desktop-table')),
      );

      expect(table.width, viewport.width);
      expect(table.width, greaterThan(900));
    });

    testWidgets('driver license filter asks the API for licenses only', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final api = _FakeAlertApiService([_documentAlert, _licenseAlert]);
      await tester.pumpWidget(_buildTestApp(api));

      await tester.tap(find.byKey(const Key('alerts-type-driver-license')));
      await tester.pumpAndSettle();

      expect(api.calls.last['type'], 'DRIVER_LICENSE');
      expect(api.calls.last['page'], '0');
      expect(find.text('Rahim Uddin'), findsWidgets);
      expect(find.text('INS-2026-0001'), findsNothing);
    });

    testWidgets('search is debounced and sent to the API', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final api = _FakeAlertApiService([_documentAlert, _licenseAlert]);
      await tester.pumpWidget(_buildTestApp(api));

      await tester.enterText(
        find.byKey(const Key('alerts-search-field')),
        'rahim',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(api.calls.last['q'], 'rahim');
      expect(api.calls.last['page'], '0');
    });

    testWidgets('driver license alert opens the driver detail route', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final api = _FakeAlertApiService([_licenseAlert]);
      final router = await _pumpWithRouter(tester, api);

      await tester.tap(find.byKey(const Key('alert-open-target-0')));
      await tester.pumpAndSettle();

      expect(router.state.matchedLocation, '/drivers/5');
      expect(find.text('Driver detail'), findsOneWidget);
    });

    testWidgets('document alert opens the vehicle detail route', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final api = _FakeAlertApiService([_documentAlert]);
      final router = await _pumpWithRouter(tester, api);

      await tester.tap(find.byKey(const Key('alert-open-target-0')));
      await tester.pumpAndSettle();

      expect(router.state.matchedLocation, '/vehicles/3');
      expect(find.text('Vehicle detail'), findsOneWidget);
    });

    testWidgets('driver uses the driver-scoped copy', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final api = _FakeAlertApiService([_licenseAlert]);
      await tester.pumpWidget(_buildTestApp(api, role: 'DRIVER'));
      await tester.pumpAndSettle();

      expect(find.text('MY COMPLIANCE'), findsOneWidget);
      expect(
        find.text(
          'Track your license and your assigned vehicle’s documents in one queue.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('driver license alert opens the driver profile', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final api = _FakeAlertApiService([_licenseAlert]);
      final router = await _pumpWithRouter(tester, api, role: 'DRIVER');

      await tester.tap(find.byKey(const Key('alert-open-target-0')));
      await tester.pumpAndSettle();

      expect(router.state.matchedLocation, '/driver/profile');
      expect(find.text('Driver profile'), findsOneWidget);
    });

    testWidgets('driver document alert opens the assigned vehicle page', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final api = _FakeAlertApiService([_documentAlert]);
      final router = await _pumpWithRouter(tester, api, role: 'DRIVER');

      await tester.tap(find.byKey(const Key('alert-open-target-0')));
      await tester.pumpAndSettle();

      expect(router.state.matchedLocation, '/driver/vehicle');
      expect(find.text('Driver vehicle'), findsOneWidget);
    });
  });
}

AuthProvider _auth({String role = 'ADMIN'}) {
  final auth = AuthProvider();
  auth.setSessionForTest(
    token: 'test-token',
    user: User(
      id: 1,
      fullName: 'Test User',
      email: 'test@stark.com',
      role: role,
    ),
  );
  return auth;
}

Widget _buildTestApp(_FakeAlertApiService api, {String role = 'ADMIN'}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: _auth(role: role)),
      ChangeNotifierProvider(create: (_) => AlertsProvider(apiService: api)),
    ],
    child: const MaterialApp(home: AlertsScreen()),
  );
}

Future<GoRouter> _pumpWithRouter(
  WidgetTester tester,
  _FakeAlertApiService api, {
  String role = 'ADMIN',
}) async {
  final provider = AlertsProvider(apiService: api);
  final router = GoRouter(
    initialLocation: '/alerts',
    routes: [
      GoRoute(
        path: '/alerts',
        builder: (_, _) => ChangeNotifierProvider.value(
          value: provider,
          child: const AlertsScreen(),
        ),
      ),
      GoRoute(
        path: '/drivers/5',
        builder: (_, _) => const Scaffold(body: Text('Driver detail')),
      ),
      GoRoute(
        path: '/vehicles/3',
        builder: (_, _) => const Scaffold(body: Text('Vehicle detail')),
      ),
      GoRoute(
        path: '/driver/profile',
        builder: (_, _) => const Scaffold(body: Text('Driver profile')),
      ),
      GoRoute(
        path: '/driver/vehicle',
        builder: (_, _) => const Scaffold(body: Text('Driver vehicle')),
      ),
    ],
  );
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: _auth(role: role),
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}
