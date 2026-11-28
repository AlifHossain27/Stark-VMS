import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/driver.dart';
import 'package:frontend/models/page_response.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/models/vehicle.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/providers/vehicle_provider.dart';
import 'package:frontend/screens/vehicle_list_screen.dart';
import 'package:frontend/services/api_exception.dart';
import 'package:frontend/services/driver_api_service.dart';
import 'package:frontend/services/vehicle_api_service.dart';
import 'package:frontend/widgets/app_shell.dart';
import 'package:frontend/widgets/confirm_dialog.dart';
import 'package:frontend/widgets/vehicle_form_dialog.dart';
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
  Future<Vehicle> create(Map<String, dynamic> vehicleData) async {
    if (failWithConflict) {
      throw ApiException(
        statusCode: 409,
        message: 'Vehicle number already exists',
        fieldErrors: {
          'vehicleNumber': 'Vehicle number already exists',
        },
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
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: auth ?? _adminAuth()),
      ChangeNotifierProvider(
        create: (_) => VehicleProvider(apiService: service),
      ),
    ],
    child: MaterialApp(home: child),
  );
}

Future<void> _pumpList(WidgetTester tester, _FakeVehicleApiService service) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    _withProviders(
      service: service,
      child: const VehicleListScreen(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapTableAction(WidgetTester tester, Key key) async {
  final finder = find.byKey(key);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _pumpFormDialog(
  WidgetTester tester,
  _FakeVehicleApiService service,
) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    _withProviders(
      service: service,
      child: VehicleFormDialog(driverApiService: _FakeDriverApiService()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _fillRequiredFields(
  WidgetTester tester, {
  String number = 'DHAKA-GA-11-9999',
}) async {
  await tester.enterText(find.byKey(const Key('vehicle-number-field')), number);
  await tester.enterText(find.byKey(const Key('vehicle-brand-field')), 'Hino');
  await tester.enterText(find.byKey(const Key('vehicle-model-field')), 'Coaster');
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

  testWidgets('register vehicle button opens the form modal', (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpList(tester, service);

    await tester.tap(find.byKey(const Key('register-vehicle-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('vehicle-form-dialog')), findsOneWidget);
    expect(
      tester.widget<TextFormField>(
        find.byKey(const Key('vehicle-number-field')),
      ).controller!.text,
      isEmpty,
    );
  });

  testWidgets('form modal uses a structured header, sections, and footer',
      (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpFormDialog(tester, service);

    expect(find.byKey(const Key('vehicle-form-header')), findsOneWidget);
    expect(find.byKey(const Key('vehicle-form-close')), findsOneWidget);
    expect(find.byKey(const Key('vehicle-form-body')), findsOneWidget);
    expect(
      find.byKey(const Key('vehicle-form-section-identity')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('vehicle-form-section-status')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('vehicle-form-section-driver')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('vehicle-form-footer')), findsOneWidget);
  });

  testWidgets('register form modal creates a vehicle', (tester) async {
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
    expect(find.byKey(const Key('vehicle-form-dialog')), findsNothing);
    expect(find.byKey(const Key('app-toast')), findsOneWidget);
    expect(find.text('Vehicle created'), findsOneWidget);
  });

  testWidgets('form modal cancel closes without saving', (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpList(tester, service);

    await tester.tap(find.byKey(const Key('register-vehicle-button')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('vehicle-form-dialog')),
        matching: find.text('Cancel'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('vehicle-form-dialog')), findsNothing);
    expect(service.createCalls, 0);
  });

  testWidgets('form modal blocks empty submission', (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpList(tester, service);

    await tester.tap(find.byKey(const Key('register-vehicle-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('vehicle-form-submit')));
    await tester.pumpAndSettle();

    expect(
      find.text('Vehicle number is required'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('vehicle-form-dialog')), findsOneWidget);
    expect(service.createCalls, 0);
  });

  testWidgets('form modal shows server field errors inline', (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle])
      ..failWithConflict = true;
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

    expect(
      find.text('Vehicle number already exists'),
      findsWidgets,
    );
    expect(find.byKey(const Key('vehicle-form-dialog')), findsOneWidget);
    expect(service.createCalls, 0);
  });

  testWidgets('form modal offers verified drivers and sends driverId',
      (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpFormDialog(tester, service);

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

  testWidgets('INACTIVE form status clears the selected driver',
      (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpFormDialog(tester, service);

    final dropdown = find.byKey(const Key('vehicle-driver-dropdown'));
    await tester.ensureVisible(dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rahim Uddin'));
    await tester.pumpAndSettle();

    final inactiveChip =
        find.byKey(const Key('vehicle-status-INACTIVE'));
    await tester.ensureVisible(inactiveChip);
    await tester.tap(inactiveChip);
    await tester.pumpAndSettle();

    await _fillRequiredFields(tester);
    await tester.tap(find.byKey(const Key('vehicle-form-submit')));
    await tester.pumpAndSettle();

    expect(service.createCalls, 1);
    expect(service.lastCreateData?['driverId'], isNull);
  });

  testWidgets('table edit action opens a prefilled form modal', (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpList(tester, service);

    await _tapTableAction(tester, const ValueKey('edit-vehicle-1'));

    expect(find.byKey(const Key('vehicle-form-dialog')), findsOneWidget);
    expect(find.text('Edit vehicle'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    expect(
      tester.widget<TextFormField>(
        find.byKey(const Key('vehicle-number-field')),
      ).controller!.text,
      _vehicle.vehicleNumber,
    );
  });

  testWidgets('table view action opens a details modal', (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpList(tester, service);

    await _tapTableAction(tester, const ValueKey('view-vehicle-1'));

    expect(find.byKey(const Key('vehicle-details-dialog')), findsOneWidget);
    expect(find.text(_vehicle.vehicleNumber), findsWidgets);
  });

  testWidgets('table delete action confirms and deletes', (tester) async {
    final service = _FakeVehicleApiService(const [_vehicle]);
    await _pumpList(tester, service);

    await _tapTableAction(tester, const ValueKey('delete-vehicle-1'));

    expect(find.byType(ConfirmDialog), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(ConfirmDialog),
        matching: find.text('Delete Vehicle'),
      ).last,
    );
    await tester.pumpAndSettle();

    expect(service.deleteCalls, 1);
    expect(find.byKey(const Key('app-toast')), findsOneWidget);
    expect(find.text('Vehicle deleted'), findsOneWidget);
  });

  testWidgets('shell register button opens the same form modal', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final service = _FakeVehicleApiService(const [_vehicle]);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: _adminAuth(),
        child: ChangeNotifierProvider(
          create: (_) => VehicleProvider(apiService: service),
          child: MaterialApp(
            home: AppShell(
              currentLocation: '/drivers/new',
              child: const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('app-shell-register-vehicle-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('vehicle-form-dialog')), findsOneWidget);
  });

  testWidgets('form modal is responsive at 390px', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final service = _FakeVehicleApiService(const [_vehicle]);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => VehicleProvider(apiService: service),
        child: const MaterialApp(home: VehicleFormDialog()),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
