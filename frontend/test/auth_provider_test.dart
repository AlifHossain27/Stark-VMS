import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/auth_response.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/services/api_exception.dart';
import 'package:frontend/services/auth_api_service.dart';
import 'package:frontend/services/token_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockSuccessAuthApiService extends AuthApiService {
  @override
  Future<AuthResponse> login({required String email, required String password}) async {
    return AuthResponse(
      accessToken: 'fake-jwt-token',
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

  @override
  Future<AuthResponse> register({
    required String fullName,
    required String email,
    required String password,
    bool registerAsDriver = false,
  }) async {
    return AuthResponse(
      accessToken: 'fake-jwt-token-register',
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

  @override
  Future<User> getMe(String token) async {
    return User(
      id: 1,
      fullName: 'Tony Stark',
      email: 'tony@stark.com',
      role: 'ADMIN',
      createdAt: DateTime.now(),
    );
  }
}

class MockErrorAuthApiService extends AuthApiService {
  @override
  Future<AuthResponse> login({required String email, required String password}) async {
    throw ApiException(
      statusCode: 401,
      message: 'Invalid email or password',
      code: 'INVALID_CREDENTIALS',
    );
  }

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AuthProvider Tests', () {
    test('login success updates state and persists session', () async {
      final authProvider = AuthProvider(
        apiService: MockSuccessAuthApiService(),
        storageService: TokenStorageService(),
      );

      final success = await authProvider.login('tony@stark.com', 'Admin123!');
      expect(success, isTrue);
      expect(authProvider.isAuthenticated, isTrue);
      expect(authProvider.isAdmin, isTrue);
      expect(authProvider.user?.email, 'tony@stark.com');
      expect(authProvider.token, 'fake-jwt-token');

      // Verify SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('stark_vms_token'), 'fake-jwt-token');
      expect(prefs.getString('stark_vms_user'), contains('tony@stark.com'));
    });

    test('login failure sets error message and unauthenticated state', () async {
      final authProvider = AuthProvider(
        apiService: MockErrorAuthApiService(),
        storageService: TokenStorageService(),
      );

      final success = await authProvider.login('wrong@stark.com', 'BadPass123!');
      expect(success, isFalse);
      expect(authProvider.isAuthenticated, isFalse);
      expect(authProvider.errorMessage, 'Invalid email or password');
    });

    test('register success immediately logs in user per Rule 12', () async {
      final authProvider = AuthProvider(
        apiService: MockSuccessAuthApiService(),
        storageService: TokenStorageService(),
      );

      final success = await authProvider.register(
        fullName: 'Peter Parker',
        email: 'peter@stark.com',
        password: 'Password123!',
      );

      expect(success, isTrue);
      expect(authProvider.isAuthenticated, isTrue);
      expect(authProvider.user?.fullName, 'Peter Parker');
      expect(authProvider.user?.role, 'USER');
      expect(authProvider.isAdmin, isFalse);
    });

    test('register failure sets fieldErrors and error message', () async {
      final authProvider = AuthProvider(
        apiService: MockErrorAuthApiService(),
        storageService: TokenStorageService(),
      );

      final success = await authProvider.register(
        fullName: 'Tony Stark',
        email: 'tony@stark.com',
        password: 'Password123!',
      );

      expect(success, isFalse);
      expect(authProvider.fieldErrors['email'], 'already exists');
    });

    test('logout clears state and storage', () async {
      final storage = TokenStorageService();
      await storage.saveSession(
        token: 'existing-token',
        user: const User(
          id: 1,
          fullName: 'Tony Stark',
          email: 'tony@stark.com',
          role: 'ADMIN',
        ),
      );

      final authProvider = AuthProvider(
        apiService: MockSuccessAuthApiService(),
        storageService: storage,
      );

      await authProvider.initialize();
      expect(authProvider.isAuthenticated, isTrue);

      await authProvider.logout();
      expect(authProvider.isAuthenticated, isFalse);
      expect(authProvider.token, isNull);
      expect(authProvider.user, isNull);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('stark_vms_token'), isNull);
    });
  });
}

