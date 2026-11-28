import 'package:flutter/foundation.dart';

import '../models/driver.dart';
import '../services/api_exception.dart';
import '../services/driver_api_service.dart';
import 'auth_provider.dart';

class DriverProfileProvider extends ChangeNotifier {
  final DriverApiService _apiService;
  final AuthProvider? _authProvider;

  Driver? _driver;
  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  Map<String, String> _fieldErrors = const {};
  bool _isEditingPending = false;

  DriverProfileProvider({
    DriverApiService? apiService,
    AuthProvider? authProvider,
  })  : _apiService = apiService ?? DriverApiService(),
        // ignore: prefer_initializing_formals
        _authProvider = authProvider;

  Driver? get driver => _driver;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  Map<String, String> get fieldErrors => _fieldErrors;
  bool get isEditingPending => _isEditingPending;

  void setEditingPending(bool value) {
    if (_isEditingPending != value) {
      _isEditingPending = value;
      notifyListeners();
    }
  }

  void clearErrors() {
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();
  }

  Future<void> loadProfile() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final profile = await _apiService.getMe();
      _driver = profile;
      _authProvider?.syncFromDriverProfile(profile);
      _isLoading = false;
      notifyListeners();
    } on ApiException catch (e) {
      _isLoading = false;
      _errorMessage = e.userFriendlyMessage;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Failed to load driver profile: $e';
      notifyListeners();
    }
  }

  Future<bool> updateProfile(Map<String, dynamic> data) async {
    _isSaving = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final updated = await _apiService.updateMe(data);
      _driver = updated;
      _authProvider?.syncFromDriverProfile(updated);
      _isSaving = false;
      _isEditingPending = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _isSaving = false;
      _errorMessage = e.userFriendlyMessage;
      _fieldErrors = e.fieldErrors;
      notifyListeners();
      return false;
    } catch (e) {
      _isSaving = false;
      _errorMessage = 'Failed to save driver profile: $e';
      notifyListeners();
      return false;
    }
  }
}
