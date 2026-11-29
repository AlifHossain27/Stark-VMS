import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/dashboard_summary.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/providers/dashboard_provider.dart';
import 'package:frontend/providers/vehicle_provider.dart';
import 'package:frontend/screens/dashboard_screen.dart';
import 'package:frontend/services/api_exception.dart';
import 'package:frontend/services/dashboard_api_service.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

class FakeSuccessDashboardApiService extends DashboardApiService {
  final DashboardSummary summary;
  FakeSuccessDashboardApiService(this.summary)
    : super(client: MockClient((_) async => http.Response('{}', 200)));

  @override
  Future<DashboardSummary> getSummary() async => summary;
}

class FakeErrorDashboardApiService extends DashboardApiService {
  final String errorMsg;
  FakeErrorDashboardApiService(this.errorMsg)
    : super(client: MockClient((_) async => http.Response('error', 500)));

  @override
  Future<DashboardSummary> getSummary() async {
    throw ApiException(statusCode: 500, message: errorMsg);
  }
}

Widget createDashboardTestWidget({
  required DashboardApiService apiService,
  User? user,
}) {
  final authProvider = AuthProvider();
  if (user != null) {
    authProvider.setUserForTesting(user);
  }

  final router = GoRouter(
    initialLocation: '/dashboard',
    routes: [
      GoRoute(
        path: '/dashboard',
        builder: (context, state) => const DashboardScreen(),
      ),
      GoRoute(
        path: '/vehicles',
        builder: (context, state) =>
            const Scaffold(body: Text('Vehicles Screen')),
      ),
      GoRoute(
        path: '/vehicles/new',
        builder: (context, state) =>
            const Scaffold(body: Text('Vehicle form screen')),
      ),
      GoRoute(
        path: '/drivers',
        builder: (context, state) =>
            const Scaffold(body: Text('Drivers Screen')),
      ),
      GoRoute(
        path: '/alerts',
        builder: (context, state) =>
            const Scaffold(body: Text('Alerts Screen')),
      ),
    ],
  );

  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
      ChangeNotifierProvider<DashboardProvider>(
        create: (_) => DashboardProvider(apiService: apiService),
      ),
      ChangeNotifierProvider<VehicleProvider>(create: (_) => VehicleProvider()),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  final sampleSummary = DashboardSummary(
    vehicles: const VehicleSummary(
      total: 3,
      active: 2,
      inactive: 0,
      maintenance: 1,
    ),
    drivers: const DriverSummaryStats(
      total: 5,
      verified: 4,
      pending: 1,
      rejected: 0,
      incomplete: 0,
      assigned: 2,
      available: 2,
    ),
    documents: const DocumentSummary(
      total: 10,
      valid: 8,
      expiringSoon: 1,
      expired: 1,
      noExpiry: 0,
      expiringSoonDays: 30,
    ),
    maintenance: const MaintenanceSummaryStats(
      totalRecords: 12,
      recordsThisMonth: 2,
      costThisMonth: 15000.0,
      totalCost: 120000.0,
      monthly: [
        MonthlyMaintenance(month: '2026-06', count: 1, totalCost: 5000.0),
        MonthlyMaintenance(month: '2026-07', count: 2, totalCost: 15000.0),
        MonthlyMaintenance(month: '2026-08', count: 3, totalCost: 25000.0),
        MonthlyMaintenance(month: '2026-09', count: 2, totalCost: 20000.0),
        MonthlyMaintenance(month: '2026-10', count: 2, totalCost: 20000.0),
        MonthlyMaintenance(month: '2026-11', count: 2, totalCost: 35000.0),
      ],
    ),
    recentMaintenance: const [],
    expiringDocuments: const [],
  );

  group('DashboardScreen', () {
    testWidgets(
      'renders KPI metrics and sections when data is loaded for ADMIN',
      (tester) async {
        final fakeService = FakeSuccessDashboardApiService(sampleSummary);
        final adminUser = const User(
          id: 1,
          fullName: 'Tony Stark',
          email: 'tony@stark.com',
          role: 'ADMIN',
        );

        await tester.pumpWidget(
          createDashboardTestWidget(apiService: fakeService, user: adminUser),
        );
        await tester.pumpAndSettle();

        // Welcome Banner
        expect(find.text('Welcome back, Tony Stark'), findsOneWidget);
        expect(find.text('Register Vehicle'), findsOneWidget);

        // Section Headings
        expect(find.text('Fleet Readiness'), findsOneWidget);
        expect(find.text('Compliance & Drivers'), findsOneWidget);

        // Vehicle KPIs
        expect(find.text('Total Vehicles'), findsOneWidget);
        expect(find.text('Active Fleet'), findsOneWidget);
        expect(find.text('In Maintenance'), findsOneWidget);

        // Compliance & Drivers KPIs
        expect(find.text('Expired Documents'), findsOneWidget);
        expect(find.text('Expiring Soon (30d)'), findsOneWidget);
        expect(find.text('Pending Driver Reviews'), findsOneWidget);
        expect(find.text('Available Drivers'), findsOneWidget);

        // 6-Month Expenditure Chart
        expect(
          find.text('Maintenance Expenditure (Last 6 Months)'),
          findsOneWidget,
        );
      },
    );

    testWidgets('register button navigates to the vehicle form page', (
      tester,
    ) async {
      final adminUser = const User(
        id: 1,
        fullName: 'Tony Stark',
        email: 'tony@stark.com',
        role: 'ADMIN',
      );

      await tester.pumpWidget(
        createDashboardTestWidget(
          apiService: FakeSuccessDashboardApiService(sampleSummary),
          user: adminUser,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('dashboard-register-vehicle-button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Vehicle form screen'), findsOneWidget);
      expect(find.byKey(const Key('vehicle-form-dialog')), findsNothing);
    });

    testWidgets('renders error banner when API fails', (tester) async {
      final fakeService = FakeErrorDashboardApiService(
        'Failed to fetch summary',
      );

      await tester.pumpWidget(
        createDashboardTestWidget(apiService: fakeService),
      );
      await tester.pumpAndSettle();

      expect(find.text('Failed to fetch summary'), findsOneWidget);
      expect(find.byIcon(Icons.refresh), findsOneWidget);
    });
  });
}
