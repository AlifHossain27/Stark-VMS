import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_alerts_provider.dart';
import 'package:frontend/models/driver.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/models/vehicle.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/screens/vehicle_form_screen.dart';
import 'package:frontend/services/driver_api_service.dart';
import 'package:frontend/services/vehicle_api_service.dart';
import 'package:frontend/widgets/app_shell.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

class _FakeVehicleApiService extends VehicleApiService {
  _FakeVehicleApiService()
    : super(client: MockClient((_) async => http.Response('[]', 200)));

  @override
  Future<List<Vehicle>> getAll() async => [];

  @override
  Future<Vehicle> getById(int id) async => Vehicle(
    id: id,
    vehicleNumber: 'DHAKA-11-2233',
    brand: 'Toyota',
    model: 'Hiace',
    company: 'Stark Logistics',
    vehicleType: 'VAN',
    status: 'ACTIVE',
  );
}

class _FakeDriverApiService extends DriverApiService {
  _FakeDriverApiService()
    : super(client: MockClient((_) async => http.Response('[]', 200)));

  @override
  Future<List<DriverOption>> getVerifiedDrivers() async => const [];
}

Widget _createTestWidget({String initialLocation = '/vehicles/new'}) {
  final auth = AuthProvider();
  auth.setSessionForTest(
    token: 'test-token',
    user: const User(
      id: 1,
      fullName: 'Tony Stark',
      email: 'tony@stark.com',
      role: 'ADMIN',
    ),
  );

  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(currentLocation: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/vehicles/new',
            builder: (context, state) => VehicleFormScreen(
              vehicleApiService: _FakeVehicleApiService(),
              driverApiService: _FakeDriverApiService(),
            ),
          ),
          GoRoute(
            path: '/vehicles/:id/edit',
            builder: (context, state) => VehicleFormScreen(
              vehicleId: int.parse(state.pathParameters['id'] ?? '0'),
              vehicleApiService: _FakeVehicleApiService(),
              driverApiService: _FakeDriverApiService(),
            ),
          ),
        ],
      ),
    ],
  );

  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider.value(value: fakeAlertsProvider()),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  testWidgets(
    'register vehicle page uses the shell scrollbar and gutter scroll',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_createTestWidget());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('vehicle-form-header')), findsOneWidget);
      expect(find.byKey(const Key('vehicle-form-journey')), findsOneWidget);

      final scrollable = find.byKey(const Key('vehicle-form-scroll-view'));
      expect(scrollable, findsOneWidget);

      final controller = ShellScrollController.maybeOf(
        tester.element(scrollable),
      );
      expect(controller, isNotNull);
      expect(controller!.hasClients, isTrue);
      expect(controller.position.maxScrollExtent, greaterThan(0));

      final scrollbar = find.byKey(const Key('app-shell-scrollbar'));
      expect(scrollbar, findsOneWidget);
      expect(tester.getRect(scrollbar).right, 1920.0);

      // The desktop sidebar ends at x=261 and the centred 1280px content starts
      // near x=450, so x=300 is in the left gutter.
      await tester.sendEventToBinding(
        const PointerScrollEvent(
          position: Offset(300, 400),
          scrollDelta: Offset(0, 240),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.offset, 240.0);
    },
  );

  testWidgets(
    'edit vehicle page uses the same shell scrollbar and gutter scroll',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _createTestWidget(initialLocation: '/vehicles/8/edit'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Edit Vehicle'), findsWidgets);
      expect(find.byKey(const Key('vehicle-form-header')), findsOneWidget);
      expect(find.byKey(const Key('vehicle-form-journey')), findsOneWidget);

      final scrollable = find.byKey(const Key('vehicle-form-scroll-view'));
      expect(scrollable, findsOneWidget);

      final controller = ShellScrollController.maybeOf(
        tester.element(scrollable),
      );
      expect(controller, isNotNull);
      expect(controller!.hasClients, isTrue);
      expect(controller.position.maxScrollExtent, greaterThan(0));

      final scrollbar = find.byKey(const Key('app-shell-scrollbar'));
      expect(scrollbar, findsOneWidget);
      expect(tester.getRect(scrollbar).right, 1920.0);

      await tester.sendEventToBinding(
        const PointerScrollEvent(
          position: Offset(300, 400),
          scrollDelta: Offset(0, 240),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.offset, 240.0);
    },
  );
}
