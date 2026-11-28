import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/auth_response.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/screens/register_screen.dart';
import 'package:frontend/services/api_exception.dart';
import 'package:frontend/services/auth_api_service.dart';
import 'package:frontend/services/token_storage_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockSuccessRegisterService extends AuthApiService {
  @override
  Future<AuthResponse> register({
    required String fullName,
    required String email,
    required String password,
    bool registerAsDriver = false,
  }) async {
    return AuthResponse(
      accessToken: 'token-reg-123',
      tokenType: 'Bearer',
      expiresIn: 3600,
      user: User(
        id: 2,
        fullName: fullName,
        email: email,
        role: 'USER',
        createdAt: DateTime.now(),
      ),
    );
  }
}

class MockConflictRegisterService extends AuthApiService {
  @override
  Future<AuthResponse> register({
    required String fullName,
    required String email,
    required String password,
    bool registerAsDriver = false,
  }) async {
    throw ApiException(
      statusCode: 409,
      message: 'User already exists with email $email',
      code: 'DUPLICATE_RESOURCE',
      fieldErrors: {'email': 'already exists'},
    );
  }
}

Widget createRegisterTestWidget({AuthProvider? authProvider}) {
  final auth = authProvider ?? AuthProvider();
  return ChangeNotifierProvider.value(
    value: auth,
    child: const MaterialApp(
      home: RegisterScreen(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('RegisterScreen Tests', () {
    testWidgets('renders register form inputs and submit button', (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(createRegisterTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('Create your account'), findsOneWidget);
      expect(find.text('Full name'), findsOneWidget);
      expect(find.text('Email address'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Confirm password'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Create account'), findsOneWidget);
    });

    testWidgets('validates input formats and matching passwords', (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(createRegisterTestWidget());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. Tony Stark'),
        'T', // too short
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'name@company.com'),
        'not-an-email',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, '8-72 characters (letters & numbers)'),
        'short',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Re-enter your password'),
        'mismatch',
      );

      final submitFinder = find.widgetWithText(FilledButton, 'Create account');
      await tester.ensureVisible(submitFinder);
      await tester.tap(submitFinder);
      await tester.pumpAndSettle();

      expect(find.text('Full name must be at least 2 characters'), findsOneWidget);
      expect(find.text('Please enter a valid email address'), findsOneWidget);
      expect(find.text('Password must be between 8 and 72 characters'), findsOneWidget);
      expect(find.text('Passwords do not match'), findsOneWidget);
    });

    testWidgets('displays conflict error banner when duplicate email returned from server', (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final auth = AuthProvider(
        apiService: MockConflictRegisterService(),
        storageService: TokenStorageService(),
      );

      await tester.pumpWidget(createRegisterTestWidget(authProvider: auth));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. Tony Stark'),
        'Tony Stark',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'name@company.com'),
        'tony@stark.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, '8-72 characters (letters & numbers)'),
        'Password123!',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Re-enter your password'),
        'Password123!',
      );

      final submitFinder = find.widgetWithText(FilledButton, 'Create account');
      await tester.ensureVisible(submitFinder);
      await tester.tap(submitFinder);
      await tester.pumpAndSettle();

      expect(find.text('User already exists with email tony@stark.com'), findsOneWidget);
      expect(find.text('already exists'), findsOneWidget);
    });
  });
}
