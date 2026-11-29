import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/driver.dart';
import 'package:frontend/models/driver_summary.dart';
import 'package:frontend/models/page_response.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/models/vehicle.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/providers/vehicle_provider.dart';
import 'package:frontend/screens/vehicle_form_screen.dart';
import 'package:frontend/screens/vehicle_list_screen.dart';
import 'package:frontend/services/api_exception.dart';
import 'package:frontend/services/driver_api_service.dart';
import 'package:frontend/services/vehicle_api_service.dart';
import 'package:frontend/widgets/confirm_dialog.dart';
import 'package:frontend/widgets/vehicle_details_dialog.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeVehicleApiService extends VehicleApiService {
  final List<Vehicle> _vehicles;
  int createCalls = 0;
  int updateCalls = 0;
  int deleteCalls = 0;
  bool _deleted = false;
  bool failWithConflict = false;
  Map<String, dynamic>? lastCreateData;

  _FakeVehicleApiService(this._vehicles)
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
    final content = _deleted ? <Vehicle>[] : _vehicles;
    return PageResponse<Vehicle>(
      content: content,
      page: page,
      size: size,
      totalElements: content.length,
      totalPages: content.isEmpty ? 0 : 1,
      first: true,
      last: true,
    );
  }

  @override
  Future<Vehicle> getById(int id) async => _vehicle;

  @override
  Future<Vehicle> create(Map<String, dynamic> vehicleData) async {
    if (failWithConflict) {
      throw ApiException(
        statusCode: 409,
        message: 'Vehicle number already exists',
        fieldErrors: {'vehicleNumber': 'Vehicle number already exists'},
      );
    }
    createCalls++;
    lastCreateData = Map<String, dynamic>.from(vehicleData);
    return _vehicleFromData(99, vehicleData);
  }

  @override
  Future<Vehicle> update(int id, Map<String, dynamic> vehicleData) async {
    updateCalls++;
    return _vehicleFromData(id, vehicleData);
  }

  @override
  Future<void> delete(int id) async {
    deleteCalls++;
    _deleted = true;
  }

  Vehicle _vehicleFromData(int id, Map<String, dynamic> data) {
    return Vehicle(
      id: id,
      vehicleNumber: data['vehicleNumber'] as String,
      brand: data['brand'] as String,
      model: data['model'] as String,
      company: data['company'] as String,
      vehicleType: data['vehicleType'] as String,
      status: data['status'] as String,
    );
  }
}

class _FlakyDriverApiService extends DriverApiService {
  int calls = 0;

  _FlakyDriverApiService()
    : super(client: MockClient((_) async => http.Response('[]', 200)));

  @override
  Future<List<DriverOption>> getVerifiedDrivers() async {
    calls++;
    if (calls == 1) {
      throw ApiException(statusCode: 403, message: 'Driver list forbidden');
    }
    return const [
      DriverOption(
        id: 3,
        fullName: 'Rahim Uddin',
        licenseExpiryStatus: 'VALID',
      ),
    ];
  }
}

class _FakeDriverApiService extends DriverApiService {
  _FakeDriverApiService()
    : super(client: MockClient((_) async => http.Response('[]', 200)));

  @override
  Future<List<DriverOption>> getVerifiedDrivers() async {
    return const [
      DriverOption(
        id: 3,
        fullName: 'Rahim Uddin',
        phone: '+8801700000003',
        licenseExpiryStatus: 'VALID',
      ),
      DriverOption(
        id: 4,
        fullName: 'Karim Uddin',
        licenseExpiryStatus: 'VALID',
        assignedVehicleId: 2,
        assignedVehicleNumber: 'DHAKA-GA-11-1000',
      ),
      DriverOption(
        id: 5,
        fullName: 'Expired Driver',
        licenseExpiryStatus: 'EXPIRED',
      ),
    ];
  }
}

const _vehicle = Vehicle(
  id: 1,
  vehicleNumber: 'DHAKA-GA-11-2233',
  brand: 'Toyota',
  model: 'Hiace',
  company: 'Stark Logistics',
  vehicleType: 'VAN',
  status: 'ACTIVE',
);

final _vehicleWithDriver = _vehicle.copyWith(
  driver: DriverSummary(
    id: 3,
    fullName: 'Rahim Uddin',
    phone: '+8801700000003',
    email: 'rahim@example.com',
    licenseNumber: 'DL-12345',
    licenseExpiryDate: DateTime(2027, 5, 20),
    licenseExpiryStatus: 'VALID',
    verificationStatus: 'VERIFIED',
    dateOfBirth: DateTime(1990, 1, 2),
    address: 'Dhaka, Bangladesh',
  ),
);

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

Widget _withProviders({
  required Widget child,
  required _FakeVehicleApiService service,
  AuthProvider? auth,
  GoRouter? router,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: auth ?? _adminAuth()),
      ChangeNotifierProvider(
        create: (_) => VehicleProvider(apiService: service),
      ),
    ],
    child: router == null
        ? MaterialApp(home: child)
        : MaterialApp.router(routerConfig: router),
  );
}

Future<GoRouter> _pumpList(
  WidgetTester tester,
  _FakeVehicleApiService service,
) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: '/vehicles',
    routes: [
      GoRoute(
        path: '/vehicles',
        builder: (context, state) => const VehicleListScreen(),
      ),
      GoRoute(
        path: '/vehicles/new',
        builder: (context, state) => VehicleFormScreen(
          vehicleApiService: service,
          driverApiService: _FakeDriverApiService(),
        ),
      ),
      GoRoute(
        path: '/vehicles/:id/edit',
        builder: (context, state) => VehicleFormScreen(
          vehicleId: int.parse(state.pathParameters['id'] ?? '0'),
          vehicleApiService: service,
          driverApiService: _FakeDriverApiService(),
        ),
      ),
      GoRoute(
        path: '/vehicles/:id',
        builder: (context, state) => Scaffold(
          body: Text('Vehicle detail ${state.pathParameters['id']}'),
        ),
      ),
    ],
  );

  await tester.pumpWidget(
    _withProviders(
      service: service,
      child: const SizedBox.shrink(),
      router: router,
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

Future<void> _tapTableAction(WidgetTester tester, Key actionKey) async {
  final menu = find.byKey(const Key('vehicle-actions-1'));
  await tester.ensureVisible(menu);
  await tester.tap(menu);
  await tester.pumpAndSettle();

  final finder = find.byKey(actionKey);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<GoRouter> _pumpFormPage(
  WidgetTester tester,
  _FakeVehicleApiService service, {
  int? vehicleId,
  DriverApiService? driverApiService,
}) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final drivers = driverApiService ?? _FakeDriverApiService();
  final router = GoRouter(
    initialLocation: vehicleId == null
        ? '/vehicles/new'
        : '/vehicles/$vehicleId/edit',
    routes: [
      GoRoute(
        path: '/vehicles',
        builder: (context, state) => const VehicleListScreen(),
      ),
      GoRoute(
        path: '/vehicles/new',
        builder: (context, state) => VehicleFormScreen(
          vehicleApiService: service,
          driverApiService: drivers,
        ),
      ),
      GoRoute(
        path: '/vehicles/:id/edit',
        builder: (context, state) => VehicleFormScreen(
          vehicleId: int.parse(state.pathParameters['id'] ?? '0'),
          vehicleApiService: service,
          driverApiService: drivers,
        ),
      ),
    ],
  );

  await tester.pumpWidget(
    _withProviders(
      service: service,
      child: const SizedBox.shrink(),
      router: router,
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

Future<void> _fillRequiredFields(
  WidgetTester tester, {
  String number = 'DHAKA-GA-11-9999',
}) async {
  await tester.enterText(find.byKey(const Key('vehicle-number-field')), number);
  await tester.enterText(find.byKey(const Key('vehicle-brand-field')), 'Hino');
  await tester.enterText(
    find.byKey(const Key('vehicle-model-field')),
    'Coaster',
  );
  await tester.enterText(
    find.byKey(const Key('vehicle-company-field')),
    'Stark Transit',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('register vehicle button navigates to the form page', (
    tester,
  ) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    final router = await _pumpList(tester, service);

    await tester.tap(find.byKey(const Key('register-vehicle-button')));
    await tester.pumpAndSettle();

    expect(router.state.matchedLocation, '/vehicles/new');
    expect(find.byKey(const Key('vehicle-form-dialog')), findsNothing);
    expect(find.byKey(const Key('vehicle-form-submit')), findsOneWidget);
    expect(find.byKey(const Key('vehicle-documents-section')), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('vehicle-number-field')))
          .controller!
          .text,
      isEmpty,
    );
  });

  testWidgets('form page uses a modern header, journey strip and footer', (
    tester,
  ) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpFormPage(tester, service);

    expect(find.byKey(const Key('vehicle-form-header')), findsOneWidget);
    expect(find.byKey(const Key('vehicle-form-close')), findsOneWidget);
    expect(find.byKey(const Key('vehicle-form-scroll-view')), findsOneWidget);
    expect(find.byKey(const Key('vehicle-form-journey')), findsOneWidget);
    expect(find.byKey(const Key('vehicle-form-footer')), findsOneWidget);
    expect(find.byKey(const Key('vehicle-form-dialog')), findsNothing);
  });

  testWidgets('vehicle form page creates a vehicle', (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpList(tester, service);

    await tester.tap(find.byKey(const Key('register-vehicle-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('vehicle-number-field')),
      'DHAKA-GA-11-9999',
    );
    await tester.enterText(
      find.byKey(const Key('vehicle-brand-field')),
      'Hino',
    );
    await tester.enterText(
      find.byKey(const Key('vehicle-model-field')),
      'Coaster',
    );
    await tester.enterText(
      find.byKey(const Key('vehicle-company-field')),
      'Stark Transit',
    );
    await tester.tap(find.byKey(const Key('vehicle-form-submit')));
    await tester.pumpAndSettle();

    expect(service.createCalls, 1);
    expect(find.text('Vehicle detail 99'), findsOneWidget);
    expect(find.byKey(const Key('vehicle-form-dialog')), findsNothing);
    expect(find.byKey(const Key('app-toast')), findsOneWidget);
    expect(find.text('Vehicle created'), findsOneWidget);
  });

  testWidgets('form page cancel returns to the list without saving', (
    tester,
  ) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    final router = await _pumpFormPage(tester, service);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(router.state.matchedLocation, '/vehicles');
    expect(service.createCalls, 0);
  });

  testWidgets('form page blocks empty submission', (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpFormPage(tester, service);

    await tester.tap(find.byKey(const Key('vehicle-form-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Vehicle number is required'), findsOneWidget);
    expect(find.byKey(const Key('vehicle-form-scroll-view')), findsOneWidget);
    expect(service.createCalls, 0);
  });

  testWidgets('form page shows server field errors inline', (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle])
      ..failWithConflict = true;
    await _pumpFormPage(tester, service);

    await tester.enterText(
      find.byKey(const Key('vehicle-number-field')),
      'DHAKA-GA-11-9999',
    );
    await tester.enterText(
      find.byKey(const Key('vehicle-brand-field')),
      'Hino',
    );
    await tester.enterText(
      find.byKey(const Key('vehicle-model-field')),
      'Coaster',
    );
    await tester.enterText(
      find.byKey(const Key('vehicle-company-field')),
      'Stark Transit',
    );
    await tester.tap(find.byKey(const Key('vehicle-form-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Vehicle number already exists'), findsWidgets);
    expect(find.byKey(const Key('vehicle-form-scroll-view')), findsOneWidget);
    expect(service.createCalls, 0);
  });

  testWidgets('form page offers verified drivers and sends driverId', (
    tester,
  ) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpFormPage(tester, service);

    final dropdown = find.byKey(const Key('vehicle-driver-dropdown'));
    await tester.ensureVisible(dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();

    expect(find.text('None (Unassigned)'), findsWidgets);
    expect(find.text('Rahim Uddin'), findsOneWidget);
    expect(find.textContaining('Assigned to DHAKA-GA-11-1000'), findsOneWidget);

    final assignedItem = tester.widget<DropdownMenuItem<int?>>(
      find
          .ancestor(
            of: find.textContaining('Assigned to DHAKA-GA-11-1000'),
            matching: find.byType(DropdownMenuItem<int?>),
          )
          .first,
    );
    expect(assignedItem.enabled, isFalse);

    await tester.tap(find.text('Rahim Uddin'));
    await tester.pumpAndSettle();
    await _fillRequiredFields(tester);
    await tester.tap(find.byKey(const Key('vehicle-form-submit')));
    await tester.pumpAndSettle();

    expect(service.createCalls, 1);
    expect(service.lastCreateData?['driverId'], 3);
  });

  testWidgets('driver load failure is visible and can be retried', (
    tester,
  ) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    final driverService = _FlakyDriverApiService();
    await _pumpFormPage(tester, service, driverApiService: driverService);

    expect(find.byKey(const Key('vehicle-driver-load-error')), findsOneWidget);

    final retry = find.text('Retry');
    await tester.ensureVisible(retry);
    await tester.tap(retry);
    await tester.pumpAndSettle();

    expect(driverService.calls, 2);
    expect(find.byKey(const Key('vehicle-driver-load-error')), findsNothing);
    expect(find.byKey(const Key('vehicle-driver-dropdown')), findsOneWidget);
  });

  testWidgets('INACTIVE form status clears the selected driver', (
    tester,
  ) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpFormPage(tester, service);

    final dropdown = find.byKey(const Key('vehicle-driver-dropdown'));
    await tester.ensureVisible(dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rahim Uddin'));
    await tester.pumpAndSettle();

    final inactiveChip = find.byKey(const Key('vehicle-status-INACTIVE'));
    await tester.ensureVisible(inactiveChip);
    await tester.tap(inactiveChip);
    await tester.pumpAndSettle();

    await _fillRequiredFields(tester);
    await tester.tap(find.byKey(const Key('vehicle-form-submit')));
    await tester.pumpAndSettle();

    expect(service.createCalls, 1);
    expect(service.lastCreateData?['driverId'], isNull);
  });

  testWidgets('table uses one actions menu like the drivers table', (
    tester,
  ) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpList(tester, service);

    final menu = find.byKey(const Key('vehicle-actions-1'));
    expect(menu, findsOneWidget);
    expect(find.byTooltip('Actions'), findsOneWidget);

    await tester.ensureVisible(menu);
    await tester.tap(menu);
    await tester.pumpAndSettle();

    expect(find.text('View Details'), findsOneWidget);
    expect(find.text('Edit Vehicle'), findsOneWidget);
    expect(find.text('Delete Vehicle'), findsOneWidget);
  });

  testWidgets('table edit action opens the prefilled edit route', (
    tester,
  ) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    final router = await _pumpList(tester, service);

    await _tapTableAction(tester, const ValueKey('edit-vehicle-1'));

    expect(router.state.matchedLocation, '/vehicles/1/edit');
    expect(find.byKey(const Key('vehicle-form-dialog')), findsNothing);
    expect(find.byKey(const Key('vehicle-form-header')), findsOneWidget);
    expect(find.text('Save Vehicle'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('vehicle-number-field')))
          .controller!
          .text,
      _vehicle.vehicleNumber,
    );
  });

  testWidgets('table view action opens the vehicle detail route', (
    tester,
  ) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    final router = await _pumpList(tester, service);

    await _tapTableAction(tester, const ValueKey('view-vehicle-1'));

    expect(router.state.uri.toString(), '/vehicles/1');
    expect(find.text('Vehicle detail 1'), findsOneWidget);
    expect(find.byKey(const Key('vehicle-details-dialog')), findsNothing);
  });

  testWidgets('vehicle number opens the vehicle detail route', (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    final router = await _pumpList(tester, service);

    final number = find.text(_vehicle.vehicleNumber).first;
    await tester.ensureVisible(number);
    await tester.tap(number);
    await tester.pumpAndSettle();

    expect(router.state.uri.toString(), '/vehicles/1');
    expect(find.text('Vehicle detail 1'), findsOneWidget);
  });

  testWidgets('details modal shows assigned driver credentials', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: VehicleDetailsDialog(vehicle: _vehicleWithDriver)),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('vehicle-details-dialog')), findsOneWidget);
    expect(find.text('Rahim Uddin'), findsWidgets);
    expect(find.text('+8801700000003'), findsWidgets);
    expect(find.text('20 May 2027'), findsOneWidget);
    expect(find.text('DL-12345'), findsOneWidget);
    expect(find.text('VALID'), findsWidgets);
    expect(find.text('VERIFIED'), findsWidgets);
    expect(find.text('2 Jan 1990'), findsOneWidget);
    expect(find.text('Dhaka, Bangladesh'), findsOneWidget);
  });

  testWidgets(
    'details modal hides private driver fields when the API omits them',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final restrictedVehicle = _vehicle.copyWith(
        driver: DriverSummary(
          id: 3,
          fullName: 'Rahim Uddin',
          phone: '+8801700000003',
          licenseExpiryDate: DateTime(2027, 5, 20),
          licenseExpiryStatus: 'EXPIRING_SOON',
          verificationStatus: 'PENDING',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(home: VehicleDetailsDialog(vehicle: restrictedVehicle)),
      );
      await tester.pumpAndSettle();

      expect(find.text('20 May 2027'), findsOneWidget);
      expect(find.text('EXPIRING SOON'), findsWidgets);
      expect(find.text('PENDING'), findsWidgets);
      expect(find.text('License Number'), findsNothing);
      expect(find.text('Date of Birth'), findsNothing);
      expect(find.text('Address'), findsNothing);
      expect(find.text('DL-12345'), findsNothing);
    },
  );

  testWidgets('details modal is responsive at 390px', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: VehicleDetailsDialog(vehicle: _vehicleWithDriver)),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('vehicle-details-dialog')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('table delete action confirms and deletes', (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpList(tester, service);

    await _tapTableAction(tester, const ValueKey('delete-vehicle-1'));

    expect(find.byType(ConfirmDialog), findsOneWidget);
    await tester.tap(
      find
          .descendant(
            of: find.byType(ConfirmDialog),
            matching: find.text('Delete Vehicle'),
          )
          .last,
    );
    await tester.pumpAndSettle();

    expect(service.deleteCalls, 1);
    expect(find.byKey(const Key('app-toast')), findsOneWidget);
    expect(find.text('Vehicle deleted'), findsOneWidget);
  });

  testWidgets('form page is responsive at 390px', (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpFormPage(tester, service);

    expect(tester.takeException(), isNull);
  });
}
