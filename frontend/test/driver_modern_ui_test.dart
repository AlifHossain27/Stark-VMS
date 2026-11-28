import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/driver.dart';
import 'package:frontend/models/driver_summary.dart';
import 'package:frontend/models/maintenance_record.dart';
import 'package:frontend/models/page_response.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/models/vehicle.dart';
import 'package:frontend/models/vehicle_document.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/providers/driver_admin_provider.dart';
import 'package:frontend/providers/vehicle_detail_provider.dart';
import 'package:frontend/screens/driver_detail_screen.dart';
import 'package:frontend/screens/driver_form_screen.dart';
import 'package:frontend/services/document_api_service.dart';
import 'package:frontend/services/driver_api_service.dart';
import 'package:frontend/services/maintenance_api_service.dart';
import 'package:frontend/services/vehicle_api_service.dart';
import 'package:frontend/widgets/vehicle_detail_view.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class _FakeDriverApiService extends DriverApiService {
  static final driver = Driver(
    id: 7,
    userId: 11,
    fullName: 'Happy Hogan',
    phone: '+8801700000000',
    email: 'happy@example.com',
    dateOfBirth: '1990-01-01',
    address: '12 Airport Road, Dhaka',
    licenseNumber: 'DL-12345',
    licenseExpiryDate: '2028-01-01',
    licenseExpiryStatus: 'VALID',
    verificationStatus: 'VERIFIED',
    verifiedAt: DateTime(2026, 11, 2, 10, 0),
    verifiedByName: 'Tony Stark',
    submittedAt: DateTime(2026, 11, 1, 9, 30),
    assignedVehicle: AssignedVehicle(
      id: 3,
      vehicleNumber: 'DHAKA-GA-11-2233',
      brand: 'Toyota',
      model: 'Hiace',
    ),
    createdAt: DateTime(2026, 10, 1, 8, 0),
    updatedAt: DateTime(2026, 11, 2, 10, 0),
  );

  @override
  Future<Driver> getById(int id) async => driver;
}

class _FakeVehicleApiService extends VehicleApiService {
  static final vehicle = Vehicle(
    id: 3,
    vehicleNumber: 'DHAKA-GA-11-2233',
    brand: 'Toyota',
    model: 'Hiace',
    company: 'Stark Logistics',
    vehicleType: 'VAN',
    status: 'ACTIVE',
    driver: DriverSummary(
      id: 7,
      fullName: 'Happy Hogan',
      phone: '+8801700000000',
      verificationStatus: 'VERIFIED',
    ),
  );

  @override
  Future<Vehicle> getById(int id) async => vehicle;
}

class _FakeDocumentApiService extends DocumentApiService {
  @override
  Future<List<VehicleDocument>> getDocuments(int vehicleId) async => const [];
}

class _FakeMaintenanceApiService extends MaintenanceApiService {
  @override
  Future<PageResponse<MaintenanceRecord>> getMaintenanceRecords(
    int vehicleId, {
    String? maintenanceType,
    String? from,
    String? to,
    int page = 0,
    int size = 10,
    String sort = 'serviceDate,desc',
  }) async {
    return PageResponse.empty();
  }

  @override
  Future<MaintenanceSummary> getSummary(int vehicleId) async =>
      const MaintenanceSummary(recordCount: 0, totalCost: 0);
}

VehicleDetailProvider _vehicleDetailProvider() {
  return VehicleDetailProvider(
    vehicleService: _FakeVehicleApiService(),
    documentService: _FakeDocumentApiService(),
    maintenanceService: _FakeMaintenanceApiService(),
  );
}

AuthProvider _adminAuth() {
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

void main() {
  testWidgets('driver detail shows the full record in the modern layout',
      (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: _adminAuth(),
        child: MaterialApp(
          home: Scaffold(
            body: DriverDetailScreen(
              driverId: 7,
              apiService: _FakeDriverApiService(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('driver-detail-header')), findsOneWidget);
    expect(find.byKey(const Key('driver-detail-scroll-view')), findsOneWidget);
    expect(find.byKey(const Key('driver-detail-actions')), findsOneWidget);
    expect(find.byKey(const Key('driver-detail-view-vehicle-button')),
        findsOneWidget);

    expect(find.text('Happy Hogan'), findsWidgets);
    expect(find.text('DRIVER ID'), findsOneWidget);
    expect(find.text('USER ID'), findsOneWidget);
    expect(find.text('VERIFIED BY'), findsOneWidget);
    expect(find.text('CREATED'), findsOneWidget);
    expect(find.text('LAST UPDATED'), findsOneWidget);
    expect(find.text('Tony Stark'), findsWidgets);
    expect(find.text('Under review'), findsOneWidget);
    expect(find.text('RECORD STATUS'), findsNothing);
    expect(find.text('Edit Driver'), findsOneWidget);
    expect(find.text('Reject Driver'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('driver edit screen uses the modern form layout', (tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: _adminAuth()),
          ChangeNotifierProvider(
            create: (_) =>
                DriverAdminProvider(apiService: _FakeDriverApiService()),
          ),
        ],
        child: MaterialApp(
          home: const DriverFormScreen(driverId: 7),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('driver-form-header')), findsOneWidget);
    expect(find.byKey(const Key('driver-form-actions')), findsOneWidget);
    expect(find.byKey(const Key('driver-form-submit-button')), findsOneWidget);
    expect(find.text('Edit Driver'), findsOneWidget);
    expect(find.text('Save Changes'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(7));
    expect(find.text('Driving licence'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('View vehicle opens the modern /vehicles/:id detail page',
      (tester) async {
    final router = GoRouter(
      initialLocation: '/drivers/7',
      routes: [
        GoRoute(
          path: '/drivers/:id',
          builder: (context, state) => DriverDetailScreen(
            driverId: 7,
            apiService: _FakeDriverApiService(),
          ),
        ),
        GoRoute(
          path: '/vehicles/:id',
          builder: (context, state) => ChangeNotifierProvider(
            create: (_) => _vehicleDetailProvider(),
            child: const VehicleDetailView(vehicleId: 3),
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: _adminAuth(),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('driver-detail-view-vehicle-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('driver-detail-view-vehicle-button')));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/vehicles/3');
    expect(find.byKey(const Key('vehicle-detail-header')), findsOneWidget);
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Documents'), findsOneWidget);
    expect(find.text('Maintenance'), findsOneWidget);
    expect(find.text('DHAKA-GA-11-2233'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
