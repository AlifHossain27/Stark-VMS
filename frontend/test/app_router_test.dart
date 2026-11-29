import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_alerts_provider.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/models/vehicle.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/providers/dashboard_provider.dart';
import 'package:frontend/providers/vehicle_provider.dart';
import 'package:frontend/router/app_router.dart';
import 'package:frontend/screens/vehicle_form_screen.dart';
import 'package:frontend/services/driver_api_service.dart';
import 'package:frontend/services/vehicle_api_service.dart';
import 'package:frontend/theme/app_theme.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

Widget createRouterTestApp({
  required GoRouter router,
  required AuthProvider authProvider,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: authProvider),
      ChangeNotifierProvider(create: (_) => VehicleProvider()),
      ChangeNotifierProvider(create: (_) => DashboardProvider()),
      ChangeNotifierProvider.value(value: fakeAlertsProvider()),
    ],
    child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
  );
}

Widget _stubbedVehicleForm(BuildContext context, GoRouterState state) {
  final client = MockClient((_) async => http.Response('[]', 200));
  return VehicleFormScreen(
    vehicleApiService: VehicleApiService(client: client),
    driverApiService: DriverApiService(client: client),
  );
}

class _VehicleByIdApiService extends VehicleApiService {
  _VehicleByIdApiService()
    : super(client: MockClient((_) async => http.Response('[]', 200)));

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

Widget _stubbedVehicleEdit(BuildContext context, GoRouterState state) {
  final client = MockClient((_) async => http.Response('[]', 200));
  return VehicleFormScreen(
    vehicleId: int.parse(state.pathParameters['id'] ?? '0'),
    vehicleApiService: _VehicleByIdApiService(),
    driverApiService: DriverApiService(client: client),
  );
}

void main() {
  tearDown(() {
    AppRouter.vehicleFormBuilder = null;
    AppRouter.vehicleEditBuilder = null;
  });

  group('AppRouter & Route Guards', () {
    testWidgets('initial route loads landing page at /', (tester) async {
      final auth = AuthProvider();
      final router = AppRouter.createRouter(auth);
      router.go('/');
      await tester.pumpWidget(
        createRouterTestApp(router: router, authProvider: auth),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Enterprise Fleet Control Built for Stark Group'),
        findsOneWidget,
      );
    });

    testWidgets(
      'authenticated user visiting / stays on landing with public navbar',
      (tester) async {
        final auth = AuthProvider();
        auth.setSessionForTest(
          token: 'valid-token',
          user: const User(
            id: 1,
            fullName: 'Tony Stark',
            email: 'tony@stark.com',
            role: 'ADMIN',
          ),
        );
        final router = AppRouter.createRouter(auth);
        router.go('/');
        await tester.pumpWidget(
          createRouterTestApp(router: router, authProvider: auth),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Enterprise Fleet Control Built for Stark Group'),
          findsOneWidget,
        );
        expect(find.widgetWithText(TextButton, 'Sign in'), findsOneWidget);
        expect(find.text('Open Dashboard'), findsNothing);
      },
    );

    testWidgets('unauthenticated access to /dashboard redirects to /login', (
      tester,
    ) async {
      final auth = AuthProvider();
      final router = AppRouter.createRouter(auth);
      router.go('/dashboard');
      await tester.pumpWidget(
        createRouterTestApp(router: router, authProvider: auth),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sign in to your account'), findsOneWidget);
    });

    testWidgets('authenticated access allows /dashboard', (tester) async {
      final auth = AuthProvider();
      auth.setSessionForTest(
        token: 'valid-token',
        user: const User(
          id: 1,
          fullName: 'Tony Stark',
          email: 'tony@stark.com',
          role: 'ADMIN',
        ),
      );
      final router = AppRouter.createRouter(auth);
      router.go('/dashboard');
      await tester.pumpWidget(
        createRouterTestApp(router: router, authProvider: auth),
      );
      await tester.pumpAndSettle();

      expect(find.text('Fleet Dashboard'), findsWidgets);
      expect(
        find.byKey(const Key('dashboard-register-vehicle-button')),
        findsOneWidget,
      );
    });

    testWidgets('authenticated access allows /vehicles', (tester) async {
      final auth = AuthProvider();
      auth.setSessionForTest(
        token: 'valid-token',
        user: const User(
          id: 1,
          fullName: 'Tony Stark',
          email: 'tony@stark.com',
          role: 'USER',
        ),
      );
      final router = AppRouter.createRouter(auth);
      router.go('/vehicles');
      await tester.pumpWidget(
        createRouterTestApp(router: router, authProvider: auth),
      );
      await tester.pumpAndSettle();

      expect(find.text('Vehicles Directory'), findsWidgets);
    });

    testWidgets('USER cannot visit /dashboard or /alerts', (tester) async {
      for (final location in const ['/dashboard', '/alerts', '/vehicles/new']) {
        final auth = AuthProvider();
        auth.setSessionForTest(
          token: 'valid-token',
          user: const User(
            id: 2,
            fullName: 'Peter Parker',
            email: 'peter@stark.com',
            role: 'USER',
          ),
        );
        final router = AppRouter.createRouter(auth);
        router.go(location);
        await tester.pumpWidget(
          createRouterTestApp(router: router, authProvider: auth),
        );
        await tester.pumpAndSettle();

        expect(router.state.matchedLocation, '/vehicles');
      }
    });

    testWidgets('DRIVER can visit /alerts', (tester) async {
      final auth = AuthProvider();
      auth.setSessionForTest(
        token: 'valid-token',
        user: const User(
          id: 3,
          fullName: 'Rahim Uddin',
          email: 'rahim@stark.com',
          role: 'DRIVER',
        ),
      );
      final router = AppRouter.createRouter(auth);
      router.go('/alerts');
      await tester.pumpWidget(
        createRouterTestApp(router: router, authProvider: auth),
      );
      await tester.pumpAndSettle();

      expect(router.state.matchedLocation, '/alerts');
    });

    testWidgets('/vehicles/new loads the vehicle form page for ADMIN', (
      tester,
    ) async {
      AppRouter.vehicleFormBuilder = _stubbedVehicleForm;
      final auth = AuthProvider();
      auth.setSessionForTest(
        token: 'valid-token',
        user: const User(
          id: 1,
          fullName: 'Tony Stark',
          email: 'tony@stark.com',
          role: 'ADMIN',
        ),
      );
      final router = AppRouter.createRouter(auth);
      router.go('/vehicles/new');
      await tester.pumpWidget(
        createRouterTestApp(router: router, authProvider: auth),
      );
      await tester.pumpAndSettle();

      expect(router.state.matchedLocation, '/vehicles/new');
      expect(find.byKey(const Key('vehicle-form-submit')), findsOneWidget);
      expect(
        find.byKey(const Key('vehicle-documents-section')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('dashboard-register-vehicle-button')),
        findsNothing,
      );
    });

    testWidgets(
      '/vehicles/:id/edit loads the modern vehicle form page for ADMIN',
      (tester) async {
        AppRouter.vehicleEditBuilder = _stubbedVehicleEdit;
        final auth = AuthProvider();
        auth.setSessionForTest(
          token: 'valid-token',
          user: const User(
            id: 1,
            fullName: 'Tony Stark',
            email: 'tony@stark.com',
            role: 'ADMIN',
          ),
        );
        final router = AppRouter.createRouter(auth);
        router.go('/vehicles/42/edit');
        await tester.pumpWidget(
          createRouterTestApp(router: router, authProvider: auth),
        );
        await tester.pumpAndSettle();

        expect(router.state.matchedLocation, '/vehicles/42/edit');
        expect(find.byKey(const Key('vehicle-form-header')), findsOneWidget);
        expect(
          find.byKey(const Key('vehicle-form-scroll-view')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('vehicle-form-submit')), findsOneWidget);
        expect(find.text('Save Vehicle'), findsOneWidget);
        expect(find.byKey(const Key('vehicle-form-dialog')), findsNothing);
      },
    );

    testWidgets(
      'authenticated user visiting /login is redirected to /dashboard',
      (tester) async {
        final auth = AuthProvider();
        auth.setSessionForTest(
          token: 'valid-token',
          user: const User(
            id: 1,
            fullName: 'Tony Stark',
            email: 'tony@stark.com',
            role: 'ADMIN',
          ),
        );
        final router = AppRouter.createRouter(auth);
        router.go('/login');
        await tester.pumpWidget(
          createRouterTestApp(router: router, authProvider: auth),
        );
        await tester.pumpAndSettle();

        expect(find.text('Fleet Dashboard'), findsWidgets);
      },
    );

    testWidgets('public /register route loads RegisterScreen', (tester) async {
      final auth = AuthProvider();
      final router = AppRouter.createRouter(auth);
      router.go('/register');
      await tester.pumpWidget(
        createRouterTestApp(router: router, authProvider: auth),
      );
      await tester.pumpAndSettle();

      expect(find.text('Create your account'), findsOneWidget);
      expect(find.text('Full name'), findsOneWidget);
    });
  });
}
