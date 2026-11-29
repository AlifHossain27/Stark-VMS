import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_alerts_provider.dart';
import 'package:frontend/models/dashboard_summary.dart';
import 'package:frontend/models/driver.dart';
import 'package:frontend/models/alert.dart';
import 'package:frontend/models/page_response.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/models/vehicle.dart';
import 'package:frontend/providers/alerts_provider.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/providers/dashboard_provider.dart';
import 'package:frontend/providers/driver_admin_provider.dart';
import 'package:frontend/providers/vehicle_provider.dart';
import 'package:frontend/screens/alerts_screen.dart';
import 'package:frontend/screens/dashboard_screen.dart';
import 'package:frontend/screens/driver_detail_screen.dart';
import 'package:frontend/screens/driver_form_screen.dart';
import 'package:frontend/screens/driver_profile_screen.dart';
import 'package:frontend/screens/driver_vehicle_screen.dart';
import 'package:frontend/screens/drivers_list_screen.dart';
import 'package:frontend/screens/landing_screen.dart';
import 'package:frontend/screens/login_screen.dart';
import 'package:frontend/screens/not_found_screen.dart';
import 'package:frontend/screens/register_screen.dart';
import 'package:frontend/screens/vehicle_detail_screen.dart';
import 'package:frontend/screens/vehicle_form_screen.dart';
import 'package:frontend/screens/vehicle_list_screen.dart';
import 'package:frontend/services/alert_api_service.dart';
import 'package:frontend/services/dashboard_api_service.dart';
import 'package:frontend/services/driver_api_service.dart';
import 'package:frontend/services/vehicle_api_service.dart';
import 'package:frontend/theme/app_theme.dart';
import 'package:frontend/widgets/app_shell.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeDashboardApiService extends DashboardApiService {
  FakeDashboardApiService()
    : super(client: MockClient((_) async => http.Response('{}', 200)));

  @override
  Future<DashboardSummary> getSummary() async => DashboardSummary(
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
      monthly: [],
    ),
    recentMaintenance: const [],
    expiringDocuments: const [],
  );
}

class FakeVehicleApiService extends VehicleApiService {
  FakeVehicleApiService()
    : super(client: MockClient((_) async => http.Response('[]', 200)));

  @override
  Future<PageResponse<Vehicle>> getVehicles({
    String? q,
    String? status,
    String? vehicleType,
    String? company,
    bool? driverAssigned,
    String? documentAlert,
    int page = 0,
    int size = 10,
    String sort = 'createdAt,desc',
  }) async {
    const vehicles = [
      Vehicle(
        id: 1,
        vehicleNumber: 'DHAKA-METRO-GA-11-2233',
        brand: 'Toyota',
        model: 'Hiace',
        company: 'Stark Logistics',
        vehicleType: 'VAN',
        status: 'ACTIVE',
      ),
    ];
    return PageResponse<Vehicle>(
      content: vehicles,
      page: page,
      size: size,
      totalElements: vehicles.length,
      totalPages: 1,
      first: true,
      last: true,
    );
  }
}

const _fakeDriver = Driver(
  id: 7,
  fullName: 'Bruce Wayne',
  phone: '+8801712000000',
  email: 'bruce@stark.com',
  dateOfBirth: '1990-05-12',
  address: '12 Gotham Road, Banani, Dhaka',
  licenseNumber: 'DL-12345678',
  licenseExpiryDate: '2030-12-31',
  licenseExpiryStatus: 'VALID',
  verificationStatus: 'INCOMPLETE',
);

const _fakeAlert = AlertItem(
  id: 'DOCUMENT-11',
  type: 'DOCUMENT',
  sourceId: 11,
  title: 'INS-2026-0001',
  documentType: 'INSURANCE',
  expiryDate: '2026-12-31',
  expiryStatus: 'EXPIRED',
  fileName: 'insurance-policy-2026.pdf',
  fileSize: 204800,
  contentType: 'application/pdf',
  fileUrl: 'https://example.com/insurance.pdf',
  vehicleId: 1,
  vehicleNumber: 'DHAKA-METRO-GA-11-2233',
);

class FakeDriverApiService extends DriverApiService {
  FakeDriverApiService()
    : super(client: MockClient((_) async => http.Response('[]', 200)));

  @override
  Future<PageResponse<Driver>> getDrivers({
    String? q,
    String? verificationStatus,
    bool? available,
    int page = 0,
    int size = 10,
    String sort = 'submittedAt,desc',
  }) async {
    return PageResponse<Driver>(
      content: const [_fakeDriver],
      page: page,
      size: size,
      totalElements: 1,
      totalPages: 1,
      first: true,
      last: true,
    );
  }

  @override
  Future<Driver> getById(int id) async => _fakeDriver;

  @override
  Future<Driver> getMe() async => _fakeDriver;
}

class FakeAlertApiService extends AlertApiService {
  FakeAlertApiService()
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
    return PageResponse<AlertItem>(
      content: const [_fakeAlert],
      page: page,
      size: size,
      totalElements: 1,
      totalPages: 1,
      first: true,
      last: true,
    );
  }
}

AuthProvider adminAuthProvider() {
  final auth = AuthProvider();
  auth.setSessionForTest(
    token: 'test-token',
    user: const User(
      id: 1,
      fullName: 'Tony Stark',
      email: 'admin@stark.com',
      role: 'ADMIN',
    ),
  );
  return auth;
}

AuthProvider driverAuthProvider() {
  final auth = AuthProvider();
  auth.setSessionForTest(
    token: 'test-token',
    user: const User(
      id: 7,
      fullName: 'Bruce Wayne',
      email: 'driver@stark.com',
      role: 'DRIVER',
      driverVerificationStatus: 'INCOMPLETE',
    ),
  );
  return auth;
}

Widget authApp(Widget child, {AuthProvider? auth}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: auth ?? adminAuthProvider()),
      ChangeNotifierProvider.value(value: fakeAlertsProvider()),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: child),
  );
}

void setViewport(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

http.Response jsonResponse(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: const <String, String>{'content-type': 'application/json'},
);

http.Client fakeApiHttpClient() => MockClient((request) async {
  final path = request.url.path;
  if (path.endsWith('/api/drivers/me')) {
    return jsonResponse(<String, dynamic>{
      'id': 7,
      'fullName': 'Bruce Wayne',
      'phone': '+8801712000000',
      'email': 'bruce@stark.com',
      'dateOfBirth': '1990-05-12',
      'address': '12 Gotham Road, Banani, Dhaka',
      'licenseNumber': 'DL-12345678',
      'licenseExpiryDate': '2030-12-31',
      'licenseExpiryStatus': 'VALID',
      'verificationStatus': 'INCOMPLETE',
      'assignedVehicle': <String, dynamic>{
        'id': 1,
        'vehicleNumber': 'DHAKA-METRO-GA-11-2233',
        'brand': 'Toyota',
        'model': 'Hiace',
      },
    });
  }
  if (path.endsWith('/api/vehicles/1/documents')) {
    return jsonResponse(<dynamic>[
      <String, dynamic>{
        'id': 11,
        'vehicleId': 1,
        'vehicleNumber': 'DHAKA-METRO-GA-11-2233',
        'documentType': 'INSURANCE',
        'documentNumber': 'INS-2026-0001',
        'expiryDate': '2026-12-31',
        'expiryStatus': 'EXPIRED',
        'fileName': 'insurance-policy-2026.pdf',
        'fileSize': 204800,
        'contentType': 'application/pdf',
        'fileUrl': 'https://example.com/insurance.pdf',
        'uploadedByName': 'Tony Stark',
      },
    ]);
  }
  if (path.endsWith('/api/vehicles/1/maintenance/summary')) {
    return jsonResponse(<String, dynamic>{
      'recordCount': 1,
      'totalCost': 15000.0,
      'lastServiceDate': '2026-10-01',
    });
  }
  if (path.endsWith('/api/vehicles/1/maintenance')) {
    return jsonResponse(<String, dynamic>{
      'content': <dynamic>[
        <String, dynamic>{
          'id': 21,
          'vehicleId': 1,
          'vehicleNumber': 'DHAKA-METRO-GA-11-2233',
          'serviceDate': '2026-10-01',
          'maintenanceType': 'SCHEDULED_SERVICE',
          'cost': 15000.0,
          'workshop': 'Stark Motors',
          'notes': 'Routine check',
        },
      ],
      'page': 0,
      'size': 10,
      'totalElements': 1,
      'totalPages': 1,
      'first': true,
      'last': true,
    });
  }
  if (path.endsWith('/api/vehicles/1')) {
    return jsonResponse(<String, dynamic>{
      'id': 1,
      'vehicleNumber': 'DHAKA-METRO-GA-11-2233',
      'brand': 'Toyota',
      'model': 'Hiace',
      'company': 'Stark Logistics',
      'vehicleType': 'VAN',
      'status': 'ACTIVE',
      'driver': <String, dynamic>{
        'id': 7,
        'fullName': 'Bruce Wayne',
        'phone': '+8801712000000',
      },
    });
  }
  return jsonResponse(<dynamic>[]);
});

Future<void> pumpWithFakeApi(WidgetTester tester, Widget app) async {
  await http.runWithClient(() async {
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
  }, fakeApiHttpClient);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  for (final width in [390.0, 500.0, 800.0, 1280.0]) {
    testWidgets('LoginScreen renders without overflow at ${width.toInt()}px', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: AuthProvider(),
          child: const MaterialApp(home: LoginScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'RegisterScreen renders without overflow at ${width.toInt()}px',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: AuthProvider(),
            child: const MaterialApp(home: RegisterScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'DashboardScreen renders without overflow at ${width.toInt()}px',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: adminAuthProvider()),
              ChangeNotifierProvider(
                create: (_) =>
                    DashboardProvider(apiService: FakeDashboardApiService()),
              ),
            ],
            child: const MaterialApp(home: DashboardScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'VehicleListScreen renders without overflow at ${width.toInt()}px',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: adminAuthProvider()),
              ChangeNotifierProvider(
                create: (_) =>
                    VehicleProvider(apiService: FakeVehicleApiService()),
              ),
            ],
            child: const MaterialApp(home: VehicleListScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'LandingScreen renders without overflow at ${width.toInt()}px',
      (tester) async {
        setViewport(tester, width);

        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.lightTheme, home: const LandingScreen()),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'VehicleFormScreen renders without overflow at ${width.toInt()}px',
      (tester) async {
        setViewport(tester, width);

        await pumpWithFakeApi(
          tester,
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: adminAuthProvider()),
              ChangeNotifierProvider(
                create: (_) =>
                    VehicleProvider(apiService: FakeVehicleApiService()),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const VehicleFormScreen(),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'VehicleDetailScreen renders without overflow at ${width.toInt()}px',
      (tester) async {
        setViewport(tester, width);

        await pumpWithFakeApi(
          tester,
          authApp(const VehicleDetailScreen(vehicleId: 1)),
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('AlertsScreen renders without overflow at ${width.toInt()}px', (
      tester,
    ) async {
      setViewport(tester, width);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: adminAuthProvider()),
            ChangeNotifierProvider(
              create: (_) => AlertsProvider(apiService: FakeAlertApiService()),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const AlertsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'DriversListScreen renders without overflow at ${width.toInt()}px',
      (tester) async {
        setViewport(tester, width);

        await tester.pumpWidget(
          authApp(
            Scaffold(
              body: DriversListScreen(apiService: FakeDriverApiService()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'DriverFormScreen renders without overflow at ${width.toInt()}px',
      (tester) async {
        setViewport(tester, width);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: adminAuthProvider()),
              ChangeNotifierProvider(
                create: (_) =>
                    DriverAdminProvider(apiService: FakeDriverApiService()),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const DriverFormScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'DriverDetailScreen renders without overflow at ${width.toInt()}px',
      (tester) async {
        setViewport(tester, width);

        await tester.pumpWidget(
          authApp(
            Scaffold(
              body: DriverDetailScreen(
                driverId: 7,
                apiService: FakeDriverApiService(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'DriverProfileScreen renders without overflow at ${width.toInt()}px',
      (tester) async {
        setViewport(tester, width);

        await tester.pumpWidget(
          authApp(
            Scaffold(
              body: DriverProfileScreen(apiService: FakeDriverApiService()),
            ),
            auth: driverAuthProvider(),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'DriverVehicleScreen renders without overflow at ${width.toInt()}px',
      (tester) async {
        setViewport(tester, width);

        await pumpWithFakeApi(
          tester,
          authApp(const DriverVehicleScreen(), auth: driverAuthProvider()),
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'NotFoundScreen renders without overflow at ${width.toInt()}px',
      (tester) async {
        setViewport(tester, width);

        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.lightTheme, home: const NotFoundScreen()),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final width in [390.0, 500.0, 800.0, 1280.0]) {
    testWidgets('AppShell renders without overflow at ${width.toInt()}px', (
      tester,
    ) async {
      setViewport(tester, width);

      await tester.pumpWidget(
        authApp(
          const AppShell(
            currentLocation: '/dashboard',
            child: SizedBox.shrink(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  }
}
