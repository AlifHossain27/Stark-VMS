import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/auth_response.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/screens/login_screen.dart';
import 'package:frontend/services/api_exception.dart';
import 'package:frontend/services/auth_api_service.dart';
import 'package:frontend/services/token_storage_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockSuccessAuthService extends AuthApiService {
  @override
  Future<AuthResponse> login({required String email, required String password}) async {
    return AuthResponse(
      accessToken: 'token-123',
      tokenType: 'Bearer',
      expiresIn: 3600,
      user: User(
        id: 1,
        fullName: 'Tony Stark',
        email: email,
        role: 'ADMIN',
        createdAt: DateTime.now(),
      ),
    );
  }
}

class MockFailAuthService extends AuthApiService {
  @override
  Future<AuthResponse> login({required String email, required String password}) async {
    throw ApiException(
      statusCode: 401,
      message: 'Invalid credentials',
      code: 'INVALID_CREDENTIALS',
    );
  }
}

Widget createLoginTestWidget({AuthProvider? authProvider}) {
  final auth = authProvider ?? AuthProvider();
  return ChangeNotifierProvider.value(
    value: auth,
    child: const MaterialApp(
      home: LoginScreen(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('LoginScreen Tests', () {
    testWidgets('renders login form inputs and actions', (tester) async {
      await tester.pumpWidget(createLoginTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('Sign in to your account'), findsOneWidget);
      expect(find.text('Email address'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
      expect(find.text('Register'), findsOneWidget);
    });

    testWidgets('validates required fields on submit', (tester) async {
      await tester.pumpWidget(createLoginTestWidget());
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      expect(find.text('Email is required'), findsOneWidget);
      expect(find.text('Password is required'), findsOneWidget);
    });

    testWidgets('displays error banner on login failure', (tester) async {
      final auth = AuthProvider(
        apiService: MockFailAuthService(),
        storageService: TokenStorageService(),
      );

      await tester.pumpWidget(createLoginTestWidget(authProvider: auth));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'name@company.com'),
        'wrong@stark.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter your password'),
        'wrongpass',
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      expect(find.text('Invalid credentials'), findsOneWidget);
    });
  });
}

