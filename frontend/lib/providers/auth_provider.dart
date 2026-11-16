import 'package:flutter/foundation.dart';
import '../models/user.dart';
import '../services/api_exception.dart';
import '../services/auth_api_service.dart';
import '../services/token_storage_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthApiService _apiService;
  final TokenStorageService _storageService;

  User? _user;
  String? _token;
  bool _isLoading = false;
  bool _isInitialized = false;
  String? _errorMessage;
  Map<String, String> _fieldErrors = const {};

  AuthProvider({
    AuthApiService? apiService,
    TokenStorageService? storageService,
  })  : _apiService = apiService ?? AuthApiService(),
        _storageService = storageService ?? TokenStorageService();

  User? get user => _user;
  String? get token => _token;
  bool get isAuthenticated => _token != null && _user != null;
  bool get isAdmin => _user?.isAdmin ?? false;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  String? get errorMessage => _errorMessage;
  Map<String, String> get fieldErrors => _fieldErrors;

  Future<void> initialize() async {
    try {
      final savedToken = await _storageService.getToken();
      final savedUser = await _storageService.getUser();

      if (savedToken != null && savedUser != null) {
        _token = savedToken;
        _user = savedUser;
        // Verify token in background
        try {
          final refreshedUser = await _apiService.getMe(savedToken);
          _user = refreshedUser;
          await _storageService.saveSession(token: savedToken, user: refreshedUser);
        } on ApiException catch (e) {
          if (e.statusCode == 401) {
            await logout();
            return;
          }
        } catch (_) {
          // Keep offline/cached user if transient network failure
        }
      }
    } finally {
      _isInitialized = true;
      notifyListeners();
    }
  }

  @visibleForTesting
  void setSessionForTest({required String token, required User user}) {
    _token = token;
    _user = user;
    _isInitialized = true;
    notifyListeners();
  }

  void clearErrors() {
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final response = await _apiService.login(
        email: email.trim(),
        password: password,
      );

      _token = response.accessToken;
      _user = response.user;
      await _storageService.saveSession(
        token: response.accessToken,
        user: response.user,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _isLoading = false;
      _errorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      notifyListeners();
      return false;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'An unexpected error occurred. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final response = await _apiService.register(
        fullName: fullName.trim(),
        email: email.trim(),
        password: password,
      );

      _token = response.accessToken;
      _user = response.user;
      await _storageService.saveSession(
        token: response.accessToken,
        user: response.user,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _isLoading = false;
      _errorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      notifyListeners();
      return false;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'An unexpected error occurred. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    _user = null;
    _token = null;
    _errorMessage = null;
    _fieldErrors = const {};
    await _storageService.clearSession();
    notifyListeners();
  }
}

