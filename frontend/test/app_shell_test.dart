import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_alerts_provider.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/providers/alerts_provider.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/providers/dashboard_provider.dart';
import 'package:frontend/providers/vehicle_provider.dart';
import 'package:frontend/router/app_router.dart';
import 'package:frontend/theme/app_theme.dart';
import 'package:frontend/widgets/app_shell.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

Widget createAppShellTestWidget({
  AuthProvider? authProvider,
  GoRouter? router,
  AlertsProvider? alertsProvider,
}) {
  final auth = authProvider ?? AuthProvider();
  final alerts = alertsProvider ?? fakeAlertsProvider();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider.value(value: alerts),
      ChangeNotifierProvider(create: (_) => VehicleProvider()),
      ChangeNotifierProvider(create: (_) => DashboardProvider()),
    ],
    child: MaterialApp.router(
      theme: AppTheme.lightTheme,
      routerConfig: router ?? AppRouter.createRouter(auth),
    ),
  );
}

void main() {
  group('AppShell Responsive Navigation', () {
    testWidgets(
      'renders desktop sidebar with role-based nav items and pending badge',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final auth = AuthProvider();
        auth.setSessionForTest(
          token: 'test-token',
          pendingDriversCount: 3,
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
          createAppShellTestWidget(
            authProvider: auth,
            router: router,
            alertsProvider: fakeAlertsProvider(
              expiringSoon: 4,
              expired: 2,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verify sidebar branding
        expect(find.text('STARK VMS'), findsOneWidget);

        // Verify ADMIN nav items and badges
        expect(find.text('Dashboard'), findsOneWidget);
        expect(find.text('Vehicles'), findsOneWidget);
        expect(find.text('Drivers'), findsOneWidget);
        expect(find.text('Compliance alerts'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
        expect(find.byKey(const Key('4 expiring soon')), findsOneWidget);
        expect(find.byKey(const Key('2 expired')), findsOneWidget);

        // Verify top bar on desktop
        expect(find.text('Fleet Dashboard'), findsWidgets);
        expect(find.text('Register vehicle'), findsNothing);

        // Navigate to Vehicles via sidebar
        await tester.tap(find.text('Vehicles').first);
        await tester.pumpAndSettle();

        expect(find.text('Vehicles Directory'), findsWidgets);
      },
    );

    testWidgets(
      'hides compliance badges when there are no alerts',
      (tester) async {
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
        await tester.pumpWidget(
          createAppShellTestWidget(authProvider: auth, router: router),
        );
        await tester.pumpAndSettle();

        expect(find.text('Compliance alerts'), findsOneWidget);
        expect(find.byKey(const Key('0 expiring soon')), findsNothing);
        expect(find.byKey(const Key('0 expired')), findsNothing);
      },
    );

    testWidgets(
      'shows compliance alerts with badges for a driver',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final auth = AuthProvider();
        auth.setSessionForTest(
          token: 'test-token',
          assignedVehicleId: 9,
          user: const User(
            id: 2,
            fullName: 'Rahim Uddin',
            email: 'rahim@stark.com',
            role: 'DRIVER',
          ),
        );
        final router = AppRouter.createRouter(auth);

        router.go('/driver/profile');
        await tester.pumpWidget(
          createAppShellTestWidget(
            authProvider: auth,
            router: router,
            alertsProvider: fakeAlertsProvider(
              expiringSoon: 1,
              expired: 3,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('My profile'), findsOneWidget);
        expect(find.text('My vehicle'), findsOneWidget);
        expect(find.text('Compliance alerts'), findsOneWidget);
        expect(find.byKey(const Key('1 expiring soon')), findsOneWidget);
        expect(find.byKey(const Key('3 expired')), findsOneWidget);
      },
    );

    testWidgets(
      'renders mobile drawer with hamburger toggle on compact screens',
      (tester) async {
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
        await tester.pumpWidget(
          createAppShellTestWidget(authProvider: auth, router: router),
        );
        await tester.pumpAndSettle();

        // Desktop sidebar shouldn't be visible directly on screen
        expect(find.text('STARK VMS'), findsNothing);

        // Drawer toggle button (hamburger icon) should be visible in AppBar
        final drawerFinder = find.byTooltip('Open navigation menu');
        expect(drawerFinder, findsOneWidget);

        // Open drawer
        await tester.tap(drawerFinder);
        await tester.pumpAndSettle();

        // Sidebar contents should now be visible inside Drawer
        expect(find.text('STARK VMS'), findsOneWidget);
        expect(find.text('Vehicles'), findsOneWidget);
        expect(find.text('Drivers'), findsOneWidget);
        expect(find.text('Compliance alerts'), findsOneWidget);
      },
    );
  });

  group('AppShell gutter scrolling', () {
    testWidgets('wheel events in the side gutters scroll the page', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1920, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(createGutterScrollTestWidget());
      await tester.pumpAndSettle();

      final pageScrollable = find.descendant(
        of: find.byType(_TallScrollPage),
        matching: find.byType(SingleChildScrollView),
      );
      final controller = ShellScrollController.maybeOf(
        tester.element(pageScrollable),
      );
      expect(controller, isNotNull);
      expect(controller!.hasClients, isTrue);
      expect(controller.offset, 0.0);

      // The desktop sidebar is 260px + 1px divider; the centred 1280px
      // content starts at ~450px, so x=300 is in the left gutter.
      const gutterPosition = Offset(300, 400);
      await tester.sendEventToBinding(
        const PointerScrollEvent(
          position: gutterPosition,
          scrollDelta: Offset(0, 240),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.offset, 240.0);
    });

    testWidgets('wheel events in the right gutter scroll the page', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1920, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(createGutterScrollTestWidget());
      await tester.pumpAndSettle();

      final pageScrollable = find.descendant(
        of: find.byType(_TallScrollPage),
        matching: find.byType(SingleChildScrollView),
      );
      final controller = ShellScrollController.maybeOf(
        tester.element(pageScrollable),
      )!;

      // The centred content ends at ~1730px, so x=1850 is in the right gutter.
      await tester.sendEventToBinding(
        const PointerScrollEvent(
          position: Offset(1850, 400),
          scrollDelta: Offset(0, 240),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.offset, 240.0);
    });

    testWidgets('page scrollbar reaches the right edge of the viewport', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1920, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(createGutterScrollTestWidget());
      await tester.pumpAndSettle();

      final scrollbar = find.byKey(const Key('app-shell-scrollbar'));
      expect(scrollbar, findsOneWidget);
      expect(tester.getRect(scrollbar).right, 1920.0);
    });

    testWidgets(
      'navigating between shell pages does not attach the controller twice',
      (tester) async {
        tester.view.physicalSize = const Size(1920, 800);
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
        final router = GoRouter(
          initialLocation: '/first',
          routes: [
            ShellRoute(
              builder: (context, state, child) =>
                  AppShell(currentLocation: state.uri.path, child: child),
              routes: [
                GoRoute(
                  path: '/first',
                  builder: (context, state) => const _TallScrollPage(),
                ),
                GoRoute(
                  path: '/second',
                  builder: (context, state) => const _TallScrollPage(),
                ),
              ],
            ),
          ],
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider.value(value: fakeAlertsProvider()),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        final initialController = ShellScrollController.maybeOf(
          tester.element(
            find
                .descendant(
                  of: find.byType(_TallScrollPage),
                  matching: find.byType(SingleChildScrollView),
                )
                .first,
          ),
        )!;
        expect(initialController.positions, hasLength(1));

        router.push('/second');
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final currentController = ShellScrollController.maybeOf(
          tester.element(
            find
                .descendant(
                  of: find.byType(_TallScrollPage),
                  matching: find.byType(SingleChildScrollView),
                )
                .last,
          ),
        )!;
        expect(currentController.positions, hasLength(1));
      },
    );

    testWidgets('gutter handler ignores wheel events over the content', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1920, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(createGutterScrollTestWidget());
      await tester.pumpAndSettle();

      final scrollable = find.descendant(
        of: find.byType(_TallScrollPage),
        matching: find.byType(SingleChildScrollView),
      );
      final controller = ShellScrollController.maybeOf(
        tester.element(scrollable),
      )!;
      // x=900 is safely inside the centred content area.
      await tester.sendEventToBinding(
        const PointerScrollEvent(
          position: Offset(900, 400),
          scrollDelta: Offset(0, 240),
        ),
      );
      await tester.pumpAndSettle();

      // The page scroll view handles its own events; the shell must not
      // forward them a second time.
      expect(controller.offset, 0.0);
    });
  });

  group('AppShell header register vehicle action', () {
    const locations = [
      '/dashboard',
      '/vehicles',
      '/vehicles/1',
      '/drivers',
      '/drivers/new',
      '/drivers/7',
      '/drivers/7/edit',
      '/alerts',
    ];

    for (final location in locations) {
      testWidgets('hides the desktop button on $location', (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(createHeaderTestWidget(location));
        await tester.pumpAndSettle();

        expect(find.text('Register vehicle'), findsNothing);
      });

      testWidgets('hides the compact button on $location', (tester) async {
        tester.view.physicalSize = const Size(500, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(createHeaderTestWidget(location));
        await tester.pumpAndSettle();

        expect(find.text('Register'), findsNothing);
      });
    }
  });
}

Widget createGutterScrollTestWidget() {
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
    initialLocation: '/dashboard',
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(currentLocation: '/dashboard', child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (context, state) => const _TallScrollPage(),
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

Widget createHeaderTestWidget(String location) {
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
    initialLocation: location,
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(currentLocation: location, child: child),
        routes: [
          GoRoute(
            path: location,
            builder: (context, state) => const _TallScrollPage(),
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

class _TallScrollPage extends StatelessWidget {
  const _TallScrollPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        controller: ShellScrollController.maybeOf(context),
        child: const SizedBox(height: 3000),
      ),
    );
  }
}
