import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/page_response.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/models/vehicle.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/providers/vehicle_provider.dart';
import 'package:frontend/screens/vehicle_list_screen.dart';
import 'package:frontend/services/vehicle_api_service.dart';
import 'package:frontend/theme/app_spacing.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeVehicleApiService extends VehicleApiService {
  _FakeVehicleApiService()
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

Widget _createTestWidget({required AuthProvider auth}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider(
        create: (_) => VehicleProvider(apiService: _FakeVehicleApiService()),
      ),
    ],
    child: const MaterialApp(home: VehicleListScreen()),
  );
}

Future<void> _pumpAtWidth(WidgetTester tester, double width) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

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

  await tester.pumpWidget(_createTestWidget(auth: auth));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  for (final width in [800.0, 1280.0]) {
    testWidgets('vehicles pager matches the table width at ${width.toInt()}px',
        (tester) async {
      await _pumpAtWidth(tester, width);

      final tableRect = tester.getRect(find.byKey(const Key('vehicles-table')));
      final pagerRect = tester.getRect(find.byKey(const Key('vehicles-pager')));

      expect(pagerRect.left, closeTo(tableRect.left, 1.0));
      expect(pagerRect.right, closeTo(tableRect.right, 1.0));
      expect(pagerRect.width, closeTo(tableRect.width, 1.0));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('vehicles pager is full width and responsive at 390px',
      (tester) async {
    await _pumpAtWidth(tester, 390);

    final pagerRect = tester.getRect(find.byKey(const Key('vehicles-pager')));
    expect(pagerRect.width, closeTo(390 - (2 * AppSpacing.xxl), 1.0));
    expect(tester.takeException(), isNull);
  });
}
