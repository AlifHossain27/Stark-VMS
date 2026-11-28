import 'package:flutter/foundation.dart';
import '../models/driver.dart';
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
  String? _bannerMessage;
  bool _bannerIsError = false;
  bool _isServerWakingUp = false;
  int _pendingDriversCount = 0;
  int? _assignedVehicleId;

  AuthProvider({
    AuthApiService? apiService,
    TokenStorageService? storageService,
  })  : _apiService = apiService ?? AuthApiService(),
        _storageService = storageService ?? TokenStorageService();

  User? get user => _user;
  String? get token => _token;
  bool get isAuthenticated => _token != null && _user != null;
  bool get isAdmin => _user?.isAdmin ?? false;
  bool get isUser => _user?.isUser ?? false;
  bool get isDriver => _user?.isDriver ?? false;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  String? get errorMessage => _errorMessage;
  Map<String, String> get fieldErrors => _fieldErrors;
  String? get bannerMessage => _bannerMessage;
  bool get bannerIsError => _bannerIsError;
  bool get isServerWakingUp => _isServerWakingUp;
  int get pendingDriversCount => _pendingDriversCount;
  int? get assignedVehicleId => _assignedVehicleId;
  bool get hasAssignedVehicle => _assignedVehicleId != null;

  void setServerWakingUp(bool wakingUp) {
    if (_isServerWakingUp != wakingUp) {
      _isServerWakingUp = wakingUp;
      notifyListeners();
    }
  }

  void setPendingDriversCount(int count) {
    if (_pendingDriversCount != count) {
      _pendingDriversCount = count;
      notifyListeners();
    }
  }

  @visibleForTesting
  void setUserForTesting(User? user, {String? token = 'fake-test-token'}) {
    _user = user;
    _token = token;
    _isInitialized = true;
    notifyListeners();
  }

  void setAssignedVehicleId(int? vehicleId) {
    if (_assignedVehicleId != vehicleId) {
      _assignedVehicleId = vehicleId;
      notifyListeners();
    }
  }

  void syncFromDriverProfile(Driver driver) {
    bool changed = false;
    final newVehicleId = driver.assignedVehicle?.id;
    if (_assignedVehicleId != newVehicleId) {
      _assignedVehicleId = newVehicleId;
      changed = true;
    }
    if (_user != null && _user!.isDriver) {
      if (_user!.driverVerificationStatus != driver.verificationStatus ||
          _user!.fullName != driver.fullName) {
        _user = _user!.copyWith(
          fullName: driver.fullName,
          driverVerificationStatus: driver.verificationStatus,
        );
        if (_token != null) {
          _storageService.saveSession(token: _token!, user: _user!);
        }
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
    }
  }

  void showBannerMessage(String message, {bool isError = false}) {
    _bannerMessage = message;
    _bannerIsError = isError;
    notifyListeners();
  }

  void clearBannerMessage() {
    if (_bannerMessage != null) {
      _bannerMessage = null;
      _bannerIsError = false;
      notifyListeners();
    }
  }

  Future<void> initialize() async {
    try {
      final savedToken = await _storageService.getToken();
      final savedUser = await _storageService.getUser();

      if (savedToken != null && savedUser != null) {
        _token = savedToken;
        _user = savedUser;
        try {
          final refreshedUser = await _apiService.getMe(savedToken);
          _user = refreshedUser;
          await _storageService.saveSession(
            token: savedToken,
            user: refreshedUser,
          );
        } on ApiException catch (e) {
          if (e.statusCode == 401) {
            await handleSessionExpired();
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
  void setSessionForTest({
    required String token,
    required User user,
    int pendingDriversCount = 0,
    int? assignedVehicleId,
  }) {
    _token = token;
    _user = user;
    _pendingDriversCount = pendingDriversCount;
    _assignedVehicleId = assignedVehicleId;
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
    _bannerMessage = null;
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
    } catch (_) {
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
    bool registerAsDriver = false,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    _bannerMessage = null;
    notifyListeners();

    try {
      final response = await _apiService.register(
        fullName: fullName.trim(),
        email: email.trim(),
        password: password,
        registerAsDriver: registerAsDriver,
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
    } catch (_) {
      _isLoading = false;
      _errorMessage = 'An unexpected error occurred. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<void> handleSessionExpired() async {
    _user = null;
    _token = null;
    _pendingDriversCount = 0;
    _assignedVehicleId = null;
    _errorMessage = null;
    _fieldErrors = const {};
    _bannerMessage = 'Your session expired. Please sign in again.';
    _bannerIsError = true;
    await _storageService.clearSession();
    notifyListeners();
  }

  Future<void> logout() async {
    _user = null;
    _token = null;
    _pendingDriversCount = 0;
    _assignedVehicleId = null;
    _errorMessage = null;
    _fieldErrors = const {};
    _bannerMessage = null;
    _bannerIsError = false;
    await _storageService.clearSession();
    notifyListeners();
  }
}
