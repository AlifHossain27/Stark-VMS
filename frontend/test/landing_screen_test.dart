import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_alerts_provider.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/providers/vehicle_provider.dart';
import 'package:frontend/router/app_router.dart';
import 'package:frontend/theme/app_theme.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

Widget createLandingTestWidget({AuthProvider? authProvider, GoRouter? router}) {
  final auth = authProvider ?? AuthProvider();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider(create: (_) => VehicleProvider()),
      ChangeNotifierProvider.value(value: fakeAlertsProvider()),
    ],
    child: MaterialApp.router(
      theme: AppTheme.lightTheme,
      routerConfig: router ?? AppRouter.createRouter(auth),
    ),
  );
}

void main() {
  group('LandingScreen Content & Navigation', () {
    testWidgets('renders all required landing page sections and elements', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      AppRouter.router.go('/');
      await tester.pumpWidget(createLandingTestWidget());
      await tester.pumpAndSettle();

      // 1. Top Bar (public auth actions only)
      expect(find.text('STARK VMS'), findsWidgets);
      expect(find.text('Features'), findsOneWidget);
      expect(find.text('How It Works'), findsOneWidget);
      expect(find.text('Get started'), findsWidgets);
      expect(find.text('Sign in'), findsWidgets);

      // 2. Hero Section
      expect(find.text('Enterprise Fleet Control Built for Stark Group'), findsOneWidget);
      expect(find.text('Create account'), findsWidgets);
      expect(find.text('Explore features'), findsOneWidget);

      // 3. Stats Strip (3 text-only value statements, no fake numbers)
      expect(find.text('Track every vehicle'), findsOneWidget);
      expect(find.text('Never miss an expiry'), findsOneWidget);
      expect(find.text('One place for your fleet'), findsOneWidget);

      // 4. Features Section (all 6 shipped features are active)
      expect(find.text('Vehicle Registry'), findsOneWidget);
      expect(find.text('Documents & Expiry Tracking'), findsOneWidget);
      expect(find.text('Maintenance History'), findsWidgets);
      // Also listed in the footer, so more than one match is expected.
      expect(find.text('Driver Assignment'), findsWidgets);
      expect(find.text('Search & Server Filters'), findsOneWidget);
      expect(find.text('Dashboard Insights'), findsOneWidget);
      expect(find.text('Coming soon'), findsNothing);
      // Six cards plus the hero preview's "System Sync: Active" tile.
      expect(find.text('Active'), findsNWidgets(7));

      // 5. How It Works Section (3 steps)
      expect(find.text('Register vehicles'), findsOneWidget);
      expect(find.text('Track documents & service'), findsOneWidget);
      expect(find.text('Monitor from the dashboard'), findsOneWidget);

      // 6. CTA Banner
      expect(find.text('Ready to Streamline Your Fleet Operations?'), findsOneWidget);

      // 7. Footer (no back-to-top link; it is a floating page control)
      expect(find.textContaining('Stark Group VMS'), findsWidgets);
      expect(find.text('Back to top'), findsNothing);
      expect(find.byTooltip('Back to top'), findsNothing);

      // 8. No authenticated feature is reachable from the public landing page.
      expect(find.text('Open Dashboard'), findsNothing);
      expect(find.text('Go to Dashboard'), findsNothing);
      expect(find.text('View Vehicles'), findsNothing);
      expect(find.text('Dashboard'), findsNothing);
      expect(find.text('Vehicles'), findsNothing);
      expect(find.text('Register Vehicle'), findsNothing);
    });

    testWidgets('landing page only links to public sign in and register routes', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final auth = AuthProvider();
      final router = AppRouter.createRouter(auth);

      router.go('/');
      await tester.pumpWidget(createLandingTestWidget(authProvider: auth, router: router));
      await tester.pumpAndSettle();

      // Hero primary action opens the public registration screen.
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Create your account'), findsOneWidget);

      // Back to landing, the nav "Sign in" action opens the public login screen.
      router.go('/');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in to your account'), findsOneWidget);
    });

    testWidgets('floating back-to-top appears after scrolling and returns to top', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      AppRouter.router.go('/');
      await tester.pumpWidget(createLandingTestWidget());
      await tester.pumpAndSettle();

      // Hidden at the top of the page.
      expect(find.byTooltip('Back to top'), findsNothing);

      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Back to top'), findsOneWidget);

      await tester.tap(find.byTooltip('Back to top'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Back to top'), findsNothing);
    });
  });
}
