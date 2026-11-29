import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_alerts_provider.dart';
import 'package:frontend/models/driver.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/providers/driver_admin_provider.dart';
import 'package:frontend/screens/driver_form_screen.dart';
import 'package:frontend/services/driver_api_service.dart';
import 'package:frontend/widgets/app_shell.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class _FakeDriverApiService extends DriverApiService {
  static const driver = Driver(
    id: 8,
    fullName: 'Happy Hogan',
    phone: '+8801700000000',
    email: 'happy@example.com',
    dateOfBirth: '1990-01-01',
    address: '12 Airport Road, Dhaka',
    licenseNumber: 'DL-12345',
    licenseExpiryDate: '2028-01-01',
    licenseExpiryStatus: 'VALID',
    verificationStatus: 'VERIFIED',
  );

  @override
  Future<Driver> getById(int id) async => driver;
}

Widget _createTestWidget() {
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

  final driverProvider = DriverAdminProvider(
    apiService: _FakeDriverApiService(),
  );

  final router = GoRouter(
    initialLocation: '/drivers/8/edit',
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(currentLocation: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/drivers/:id/edit',
            builder: (context, state) =>
                ChangeNotifierProvider<DriverAdminProvider>.value(
                  value: driverProvider,
                  child: DriverFormScreen(
                    driverId: int.parse(state.pathParameters['id']!),
                  ),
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
  testWidgets('driver edit page uses the shell scrollbar and gutter scroll', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_createTestWidget());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('driver-form-header')), findsOneWidget);

    final scrollable = find.byKey(const Key('driver-form-scroll-view'));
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
  });

  testWidgets('driver edit page scrolls from the blank strip beside the form', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_createTestWidget());
    await tester.pumpAndSettle();

    final scrollable = find.byKey(const Key('driver-form-scroll-view'));
    final controller = ShellScrollController.maybeOf(
      tester.element(scrollable),
    )!;
    expect(controller.offset, 0.0);

    // The shell content starts near x=450 and the 800px form starts near
    // x=690, so x=550 is blank space that still belongs to the page scroller.
    await tester.sendEventToBinding(
      const PointerScrollEvent(
        position: Offset(550, 400),
        scrollDelta: Offset(0, 240),
      ),
    );
    await tester.pumpAndSettle();

    expect(controller.offset, 240.0);
    expect(tester.takeException(), isNull);
  });
}
