import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_alerts_provider.dart';
import 'package:frontend/models/driver.dart';
import 'package:frontend/models/driver_summary.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/screens/driver_detail_screen.dart';
import 'package:frontend/services/driver_api_service.dart';
import 'package:frontend/widgets/app_shell.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class _FakeDriverApiService extends DriverApiService {
  static final driver = Driver(
    id: 7,
    fullName: 'Happy Hogan',
    phone: '+8801700000000',
    email: 'happy@example.com',
    dateOfBirth: '1990-01-01',
    address: 'Dhaka',
    licenseNumber: 'DL-12345',
    licenseExpiryDate: '2028-01-01',
    licenseExpiryStatus: 'VALID',
    profilePictureUrl: 'https://example.com/profile.png',
    verificationStatus: 'PENDING',
    submittedAt: DateTime(2026, 11, 1),
    assignedVehicle: AssignedVehicle(
      id: 3,
      vehicleNumber: 'DHAKA-GA-11-2233',
      brand: 'Toyota',
      model: 'Hiace',
    ),
  );

  @override
  Future<Driver> getById(int id) async => driver;
}

Widget _createTestWidget() {
  final auth = AuthProvider();
  final router = GoRouter(
    initialLocation: '/drivers/7',
    routes: [
      ShellRoute(
        builder: (context, state, child) => AppShell(
          currentLocation: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/drivers/:id',
            builder: (context, state) => DriverDetailScreen(
              driverId: int.parse(state.pathParameters['id']!),
              apiService: _FakeDriverApiService(),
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
  testWidgets('driver detail uses the shell scrollbar and gutter scrolling',
      (tester) async {
    tester.view.physicalSize = const Size(1920, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_createTestWidget());
    await tester.pumpAndSettle();

    final scrollable = find.descendant(
      of: find.byType(DriverDetailScreen),
      matching: find.byType(SingleChildScrollView),
    );
    expect(scrollable, findsOneWidget);

    final controller = ShellScrollController.maybeOf(tester.element(scrollable));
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
  });
}
