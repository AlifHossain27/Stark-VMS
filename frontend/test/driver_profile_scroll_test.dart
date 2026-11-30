import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_alerts_provider.dart';
import 'package:frontend/models/driver.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/screens/driver_profile_screen.dart';
import 'package:frontend/services/driver_api_service.dart';
import 'package:frontend/widgets/app_shell.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class _FakeDriverApiService extends DriverApiService {
  static const driver = Driver(
    id: 7,
    fullName: 'Happy Hogan',
    phone: '+8801700000000',
    dateOfBirth: '1990-01-01',
    address: 'Dhaka',
    licenseNumber: 'DL-12345',
    licenseExpiryDate: '2028-01-01',
    profilePictureUrl: 'https://example.com/profile.png',
    licenseDocumentUrl: 'https://example.com/license.pdf',
    licenseDocumentFileName: 'license.pdf',
    licenseDocumentContentType: 'application/pdf',
    verificationStatus: 'PENDING',
  );

  @override
  Future<Driver> getMe() async => driver;
}

class _IncompleteDriverApiService extends DriverApiService {
  static const driver = Driver(
    id: 8,
    fullName: 'Peter Parker',
    phone: '+8801700000001',
    dateOfBirth: '1995-01-01',
    address: 'Dhaka',
    licenseNumber: 'DL-54321',
    licenseExpiryDate: '2028-01-01',
    verificationStatus: 'INCOMPLETE',
  );

  @override
  Future<Driver> getMe() async => driver;
}

class _VerifiedDriverApiService extends DriverApiService {
  _VerifiedDriverApiService({required this.driver});

  final Driver driver;
  Map<String, dynamic>? lastUpdate;

  @override
  Future<Driver> getMe() async => driver;

  @override
  Future<Driver> updateMe(Map<String, dynamic> data) async {
    lastUpdate = Map<String, dynamic>.from(data);
    return driver;
  }
}

Widget _createTestWidget({DriverApiService? apiService}) {
  final auth = AuthProvider();
  final router = GoRouter(
    initialLocation: '/driver/profile',
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(currentLocation: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/driver/profile',
            builder: (context, state) => DriverProfileScreen(
              apiService: apiService ?? _FakeDriverApiService(),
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
  testWidgets('driver profile uses the shell scrollbar and gutter scrolling', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_createTestWidget());
    await tester.pumpAndSettle();

    final scrollable = find.descendant(
      of: find.byType(DriverProfileScreen),
      matching: find.byType(SingleChildScrollView),
    );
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
  });

  testWidgets('driver profile shows the submitted license document', (
    tester,
  ) async {
    await tester.pumpWidget(_createTestWidget());
    await tester.pumpAndSettle();

    expect(find.text('license.pdf'), findsOneWidget);
    expect(
      find.byKey(const Key('driver-license-document-open')),
      findsOneWidget,
    );
  });

  testWidgets('incomplete driver profile shows the license document upload', (
    tester,
  ) async {
    await tester.pumpWidget(
      _createTestWidget(apiService: _IncompleteDriverApiService()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Driving license document (Required)'), findsOneWidget);
    expect(find.text('PDF, JPEG, or PNG up to 5 MB'), findsWidgets);
  });

  testWidgets(
    'verified driver can renew the license expiry date and document',
    (tester) async {
      final apiService = _VerifiedDriverApiService(
        driver: const Driver(
          id: 9,
          fullName: 'Happy Hogan',
          phone: '+8801700000000',
          email: 'happy@example.com',
          dateOfBirth: '1990-01-01',
          address: '12 Airport Road, Dhaka',
          licenseNumber: 'DL-12345',
          licenseExpiryDate: '2028-01-01',
          licenseExpiryStatus: 'VALID',
          licenseDocumentUrl: 'https://example.com/license.pdf',
          licenseDocumentFileName: 'license.pdf',
          licenseDocumentContentType: 'application/pdf',
          profilePictureUrl: 'https://example.com/profile.png',
          verificationStatus: 'VERIFIED',
        ),
      );

      await tester.pumpWidget(_createTestWidget(apiService: apiService));
      await tester.pumpAndSettle();

      final expiryField = find.byKey(
        const Key('driver-profile-license-expiry-field'),
      );
      expect(expiryField, findsOneWidget);
      expect(
        find.byKey(const Key('driver-profile-license-upload')),
        findsOneWidget,
      );
      final addressField = find.byKey(
        const Key('driver-profile-address-field'),
      );
      expect(addressField, findsOneWidget);
      final address = tester.widget<TextField>(
        find.descendant(
          of: addressField,
          matching: find.byType(TextField),
        ),
      );
      expect(address.minLines, isNull);
      expect(address.maxLines, 2);
      expect(find.text('Locked while verified'), findsNothing);

      tester.widget<TextFormField>(expiryField).controller!.text = '2032-06-30';
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(apiService.lastUpdate, isNotNull);
      expect(apiService.lastUpdate!['licenseExpiryDate'], '2032-06-30');
      expect(apiService.lastUpdate!['licenseNumber'], 'DL-12345');
      expect(apiService.lastUpdate!['address'], '12 Airport Road, Dhaka');
    },
  );
}
