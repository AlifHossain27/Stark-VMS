import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/providers/dashboard_provider.dart';
import 'package:frontend/providers/vehicle_provider.dart';
import 'package:frontend/router/app_router.dart';
import 'package:frontend/theme/app_theme.dart';
import 'package:go_router/go_router.dart';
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
    ],
    child: MaterialApp.router(
      theme: AppTheme.lightTheme,
      routerConfig: router,
    ),
  );
}

void main() {
  group('AppRouter & Route Guards', () {
    testWidgets('initial route loads landing page at /', (tester) async {
      final auth = AuthProvider();
      final router = AppRouter.createRouter(auth);
      router.go('/');
      await tester.pumpWidget(createRouterTestApp(router: router, authProvider: auth));
      await tester.pumpAndSettle();

      expect(find.text('Enterprise Fleet Control Built for Stark Group'), findsOneWidget);
    });

    testWidgets('authenticated user visiting / stays on landing with public navbar', (tester) async {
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
      await tester.pumpWidget(createRouterTestApp(router: router, authProvider: auth));
      await tester.pumpAndSettle();

      expect(find.text('Enterprise Fleet Control Built for Stark Group'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Sign in'), findsOneWidget);
      expect(find.text('Open Dashboard'), findsNothing);
    });

    testWidgets('unauthenticated access to /dashboard redirects to /login', (tester) async {
      final auth = AuthProvider();
      final router = AppRouter.createRouter(auth);
      router.go('/dashboard');
      await tester.pumpWidget(createRouterTestApp(router: router, authProvider: auth));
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
      await tester.pumpWidget(createRouterTestApp(router: router, authProvider: auth));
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
      await tester.pumpWidget(createRouterTestApp(router: router, authProvider: auth));
      await tester.pumpAndSettle();

      expect(find.text('Vehicles Directory'), findsWidgets);
    });

    testWidgets('USER cannot visit /dashboard or /alerts', (tester) async {
      for (final location in const ['/dashboard', '/alerts']) {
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

    testWidgets('/vehicles/new is retired and redirects to the dashboard',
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
      router.go('/vehicles/new');
      await tester.pumpWidget(createRouterTestApp(router: router, authProvider: auth));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('dashboard-register-vehicle-button')),
        findsOneWidget,
      );
    });

    testWidgets('/vehicles/:id/edit is retired and redirects to the dashboard',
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
      router.go('/vehicles/42/edit');
      await tester.pumpWidget(createRouterTestApp(router: router, authProvider: auth));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('dashboard-register-vehicle-button')),
        findsOneWidget,
      );
      expect(find.text('Edit Vehicle'), findsNothing);
    });

    testWidgets('authenticated user visiting /login is redirected to /dashboard', (tester) async {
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
      await tester.pumpWidget(createRouterTestApp(router: router, authProvider: auth));
      await tester.pumpAndSettle();

      expect(find.text('Fleet Dashboard'), findsWidgets);
    });

    testWidgets('public /register route loads RegisterScreen', (tester) async {
      final auth = AuthProvider();
      final router = AppRouter.createRouter(auth);
      router.go('/register');
      await tester.pumpWidget(createRouterTestApp(router: router, authProvider: auth));
      await tester.pumpAndSettle();

      expect(find.text('Create your account'), findsOneWidget);
      expect(find.text('Full name'), findsOneWidget);
    });
  });
}
