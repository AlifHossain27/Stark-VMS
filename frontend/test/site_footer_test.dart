import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/config/links.dart';
import 'package:frontend/theme/app_theme.dart';
import 'package:frontend/widgets/footer/site_footer.dart';
import 'package:go_router/go_router.dart';

Widget createFooterTestWidget() {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: const SingleChildScrollView(
            child: SiteFooter(),
          ),
        ),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const Scaffold(body: Text('Target Login')),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const Scaffold(body: Text('Target Register')),
      ),
    ],
  );

  return MaterialApp.router(
    theme: AppTheme.lightTheme,
    routerConfig: router,
  );
}

void main() {
  group('SiteFooter', () {
    testWidgets('renders all 4 columns, links, and copyright on desktop', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(createFooterTestWidget());
      await tester.pumpAndSettle();

      // 1. Brand Block
      expect(find.text('STARK VMS'), findsOneWidget);
      expect(
        find.textContaining('Enterprise fleet control, vehicle asset tracking'),
        findsOneWidget,
      );
      expect(find.text('Get started'), findsOneWidget);

      // 2. Get Started Column (public auth links only)
      expect(find.text('GET STARTED'), findsOneWidget);
      expect(find.text('Sign in'), findsOneWidget);
      expect(find.text('Create account'), findsOneWidget);
      expect(find.text('Fleet overview'), findsOneWidget);

      // No authenticated feature links are exposed
      expect(find.text('Dashboard'), findsNothing);
      expect(find.text('Vehicles'), findsNothing);
      expect(find.text('Register Vehicle'), findsNothing);

      // 3. Features Column (shipped features, no "Soon" badges)
      expect(find.text('FEATURES'), findsOneWidget);
      expect(find.text('Documents & Expiry'), findsOneWidget);
      expect(find.text('Maintenance History'), findsOneWidget);
      expect(find.text('Driver Assignment'), findsOneWidget);
      expect(find.text('Soon'), findsNothing);

      // 4. Resources Column
      expect(find.text('RESOURCES'), findsOneWidget);
      expect(find.text('About this project'), findsOneWidget);
      expect(find.text('GitHub Repository'), findsOneWidget);

      // 5. Bottom Bar (scroll-to-top is a floating page control, not a footer link)
      final year = DateTime.now().year;
      expect(find.textContaining('© $year Stark Group VMS'), findsOneWidget);
      expect(find.text('Back to top'), findsNothing);
    });

    testWidgets('feature labels do not navigate when tapped', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(createFooterTestWidget());
      await tester.pumpAndSettle();

      // Feature labels are informational, not links.
      await tester.tap(find.text('Documents & Expiry'));
      await tester.pumpAndSettle();

      // Should still be on the same page with SiteFooter, no navigation occurred
      expect(find.text('STARK VMS'), findsOneWidget);
    });

    testWidgets('external links open in a new browser tab', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final launchedUrls = <String>[];
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'launch') {
          launchedUrls.add(call.arguments['url'] as String);
        }
        return true;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      await tester.pumpWidget(createFooterTestWidget());
      await tester.pumpAndSettle();

      await tester.tap(find.text('GitHub Repository'));
      await tester.pumpAndSettle();

      expect(launchedUrls, contains(ProjectLinks.githubUrl));
      // The URL is no longer shown as an in-app toast.
      expect(find.text(ProjectLinks.githubUrl), findsNothing);
    });

    testWidgets('navigates to register from Create account link', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(createFooterTestWidget());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();

      expect(find.text('Target Register'), findsOneWidget);
    });

    testWidgets('navigates to login from Sign in link', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(createFooterTestWidget());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();

      expect(find.text('Target Login'), findsOneWidget);
    });

    testWidgets('renders cleanly on tablet (800px) and mobile (390px) without overflow', (tester) async {
      // 1. Tablet View (800px)
      tester.view.physicalSize = const Size(800, 900);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(createFooterTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('STARK VMS'), findsOneWidget);
      expect(find.text('GET STARTED'), findsOneWidget);
      expect(find.text('FEATURES'), findsOneWidget);
      expect(find.text('RESOURCES'), findsOneWidget);

      // 2. Mobile View (390px)
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(createFooterTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('STARK VMS'), findsOneWidget);
      expect(find.text('GET STARTED'), findsOneWidget);
      expect(find.text('FEATURES'), findsOneWidget);
      expect(find.text('RESOURCES'), findsOneWidget);
      expect(find.text('Back to top'), findsNothing);
    });
  });
}

