import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/theme/app_spacing.dart';
import 'package:frontend/widgets/app_toast.dart';

class _ToastTrigger extends StatelessWidget {
  const _ToastTrigger();

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: () => AppToast.success(
        context,
        'DHAKA-GA-11-2233 was created.',
        title: 'Vehicle created',
      ),
      child: const Text('Show toast'),
    );
  }
}

Future<void> _pumpTrigger(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(
      home: Scaffold(body: Center(child: _ToastTrigger())),
    ),
  );
}

void main() {
  testWidgets('AppToast shows a titled card and can be dismissed',
      (tester) async {
    await _pumpTrigger(tester);

    await tester.tap(find.text('Show toast'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('app-toast')), findsOneWidget);
    expect(find.text('Vehicle created'), findsOneWidget);
    expect(find.text('DHAKA-GA-11-2233 was created.'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline_rounded), findsOneWidget);
    expect(find.byKey(const Key('app-toast-dismiss')), findsOneWidget);

    await tester.tap(find.byKey(const Key('app-toast-dismiss')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('app-toast')), findsNothing);
  });

  testWidgets('AppToast aligns to the bottom right on desktop', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _pumpTrigger(tester);
    await tester.tap(find.text('Show toast'));
    await tester.pumpAndSettle();

    final snackBar =
        tester.widget<SnackBar>(find.byKey(const Key('app-toast')));
    expect(
      snackBar.margin,
      EdgeInsets.fromLTRB(
        1280 - AppToast.maxWidth - AppSpacing.s24,
        0,
        AppSpacing.s24,
        AppSpacing.s24,
      ),
    );

    final cardRect = tester.getRect(find.byKey(const Key('app-toast-card')));
    expect(cardRect.width, lessThanOrEqualTo(AppToast.maxWidth));
    expect(cardRect.right, closeTo(1280 - AppSpacing.s24, 1));
  });

  testWidgets('AppToast keeps inset margins on compact screens', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _pumpTrigger(tester);
    await tester.tap(find.text('Show toast'));
    await tester.pumpAndSettle();

    final snackBar =
        tester.widget<SnackBar>(find.byKey(const Key('app-toast')));
    expect(
      snackBar.margin,
      const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg,
      ),
    );
  });
}
