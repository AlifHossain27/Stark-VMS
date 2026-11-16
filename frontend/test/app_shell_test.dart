import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/providers/vehicle_provider.dart';
import 'package:frontend/router/app_router.dart';
import 'package:frontend/theme/app_theme.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

Widget createAppShellTestWidget({AuthProvider? authProvider, GoRouter? router}) {
  final auth = authProvider ?? AuthProvider();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider(create: (_) => VehicleProvider()),
    ],
    child: MaterialApp.router(
      theme: AppTheme.lightTheme,
      routerConfig: router ?? AppRouter.createRouter(auth),
    ),
  );
}

void main() {
  group('AppShell Responsive Navigation', () {
    testWidgets('renders desktop sidebar with nav items and soon badges on wide screens', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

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
      final router = AppRouter.createRouter(auth);

      router.go('/dashboard');
      await tester.pumpWidget(createAppShellTestWidget(authProvider: auth, router: router));
      await tester.pumpAndSettle();

      // Verify sidebar branding
      expect(find.text('STARK VMS'), findsOneWidget);
      expect(find.text('Fleet Portal'), findsOneWidget);

      // Verify primary nav items
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Vehicles'), findsOneWidget);

      // Verify disabled items with Soon badges
      expect(find.text('Drivers'), findsOneWidget);
      expect(find.text('Maintenance'), findsOneWidget);
      expect(find.text('Documents'), findsOneWidget);
      expect(find.text('Soon'), findsNWidgets(3));

      // Verify top bar on desktop (no shortcut back to the public site)
      expect(find.text('Fleet Dashboard'), findsWidgets);
      expect(find.text('Register Vehicle'), findsOneWidget);
      expect(find.text('Public Site'), findsNothing);
      expect(find.text('Public Landing'), findsNothing);

      // Navigate to Vehicles via sidebar
      await tester.tap(find.text('Vehicles'));
      await tester.pumpAndSettle();

      expect(find.text('Vehicles Directory'), findsWidgets);
    });

    testWidgets('renders mobile drawer with hamburger toggle on compact screens', (tester) async {
      tester.view.physicalSize = const Size(500, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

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
      final router = AppRouter.createRouter(auth);

      router.go('/dashboard');
      await tester.pumpWidget(createAppShellTestWidget(authProvider: auth, router: router));
      await tester.pumpAndSettle();

      // Desktop sidebar shouldn't be visible directly on screen
      expect(find.text('STARK VMS'), findsNothing);

      // Drawer toggle button (hamburger icon) should be visible in AppBar
      final drawerFinder = find.byTooltip('Open navigation menu');
      expect(drawerFinder, findsOneWidget);

      // Open drawer
      await tester.tap(drawerFinder);
      await tester.pumpAndSettle();

      // Drawer is open, items should now be visible
      expect(find.text('STARK VMS'), findsOneWidget);
      expect(find.text('Fleet Portal'), findsOneWidget);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Vehicles'), findsOneWidget);
      expect(find.text('Soon'), findsNWidgets(3));
      expect(find.text('Public Landing'), findsNothing);
    });
  });
}
