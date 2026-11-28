import 'dart:async';
import 'package:flutter/foundation.dart';

import '../models/driver.dart';
import '../models/page_response.dart';
import '../services/api_exception.dart';
import '../services/driver_api_service.dart';
import 'auth_provider.dart';

class DriverAdminProvider extends ChangeNotifier {
  final DriverApiService _apiService;
  final AuthProvider? _authProvider;

  PageResponse<Driver> _pagedDrivers = PageResponse.empty();
  Driver? _selectedDriver;

  bool _isLoadingList = false;
  bool _isLoadingDetail = false;
  bool _isActionRunning = false;

  String? _listError;
  String? _detailError;
  String? _actionError;
  Map<String, String> _fieldErrors = const {};

  // Search & Filter state
  String _searchQuery = '';
  String? _verificationStatus;
  int _page = 0;
  int _size = 10;
  String _sort = 'submittedAt,desc';

  Timer? _debounceTimer;

  DriverAdminProvider({
    DriverApiService? apiService,
    AuthProvider? authProvider,
  })  : _apiService = apiService ?? DriverApiService(),
        // ignore: prefer_initializing_formals
        _authProvider = authProvider;

  PageResponse<Driver> get pagedDrivers => _pagedDrivers;
  List<Driver> get drivers => _pagedDrivers.content;
  Driver? get selectedDriver => _selectedDriver;

  bool get isLoadingList => _isLoadingList;
  bool get isLoadingDetail => _isLoadingDetail;
  bool get isActionRunning => _isActionRunning;

  String? get listError => _listError;
  String? get detailError => _detailError;
  String? get actionError => _actionError;
  Map<String, String> get fieldErrors => _fieldErrors;

  String get searchQuery => _searchQuery;
  String? get verificationStatus => _verificationStatus;
  int get page => _page;
  int get size => _size;
  String get sort => _sort;

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  void clearErrors() {
    _listError = null;
    _detailError = null;
    _actionError = null;
    _fieldErrors = const {};
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _page = 0;
      loadDrivers();
    });
  }

  void setVerificationFilter(String? status) {
    if (_verificationStatus == status) return;
    _verificationStatus = status;
    _page = 0;
    loadDrivers();
  }

  void setPage(int newPage) {
    if (_page == newPage) return;
    _page = newPage;
    loadDrivers();
  }

  void setPageSize(int newSize) {
    if (_size == newSize) return;
    _size = newSize;
    _page = 0;
    loadDrivers();
  }

  void setSort(String newSort) {
    if (_sort == newSort) return;
    _sort = newSort;
    _page = 0;
    loadDrivers();
  }

  Future<void> loadDrivers() async {
    _isLoadingList = true;
    _listError = null;
    notifyListeners();

    try {
      final result = await _apiService.getDrivers(
        q: _searchQuery,
        verificationStatus: _verificationStatus,
        page: _page,
        size: _size,
        sort: _sort,
      );
      _pagedDrivers = result;

      // Also refresh pending count for the admin badge if not filtered to another status
      if (_verificationStatus == null || _verificationStatus == 'PENDING') {
        _refreshPendingBadge();
      }

      _isLoadingList = false;
      notifyListeners();
    } on ApiException catch (e) {
      _isLoadingList = false;
      _listError = e.userFriendlyMessage;
      notifyListeners();
    } catch (e) {
      _isLoadingList = false;
      _listError = 'Failed to load drivers list: $e';
      notifyListeners();
    }
  }

  Future<void> _refreshPendingBadge() async {
    try {
      final pendingPage = await _apiService.getDrivers(
        verificationStatus: 'PENDING',
        size: 1,
      );
      _authProvider?.setPendingDriversCount(pendingPage.totalElements);
    } catch (_) {}
  }

  Future<void> loadDriverDetail(int id) async {
    _isLoadingDetail = true;
    _detailError = null;
    notifyListeners();

    try {
      final driver = await _apiService.getById(id);
      _selectedDriver = driver;
      _isLoadingDetail = false;
      notifyListeners();
    } on ApiException catch (e) {
      _isLoadingDetail = false;
      _detailError = e.userFriendlyMessage;
      notifyListeners();
    } catch (e) {
      _isLoadingDetail = false;
      _detailError = 'Failed to load driver details: $e';
      notifyListeners();
    }
  }

  Future<bool> verifyDriver(int id) async {
    _isActionRunning = true;
    _actionError = null;
    notifyListeners();

    try {
      final updated = await _apiService.verify(id);
      _selectedDriver = updated;
      _isActionRunning = false;
      await loadDrivers();
      return true;
    } on ApiException catch (e) {
      _isActionRunning = false;
      _actionError = e.userFriendlyMessage;
      notifyListeners();
      return false;
    } catch (e) {
      _isActionRunning = false;
      _actionError = 'Failed to verify driver: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> rejectDriver(int id, String reason) async {
    _isActionRunning = true;
    _actionError = null;
    notifyListeners();

    try {
      final updated = await _apiService.reject(id, reason);
      _selectedDriver = updated;
      _isActionRunning = false;
      await loadDrivers();
      return true;
    } on ApiException catch (e) {
      _isActionRunning = false;
      _actionError = e.userFriendlyMessage;
      notifyListeners();
      return false;
    } catch (e) {
      _isActionRunning = false;
      _actionError = 'Failed to reject driver: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteDriver(int id) async {
    _isActionRunning = true;
    _actionError = null;
    notifyListeners();

    try {
      await _apiService.delete(id);
      _isActionRunning = false;
      await loadDrivers();
      return true;
    } on ApiException catch (e) {
      _isActionRunning = false;
      if (e.code == 'DRIVER_ASSIGNED' || e.statusCode == 409) {
        _actionError =
            'Driver is currently assigned to a vehicle. Unassign them from the vehicle before deleting.';
      } else {
        _actionError = e.userFriendlyMessage;
      }
      notifyListeners();
      return false;
    } catch (e) {
      _isActionRunning = false;
      _actionError = 'Failed to delete driver: $e';
      notifyListeners();
      return false;
    }
  }

  Future<Driver?> createDriver(Map<String, dynamic> data) async {
    _isActionRunning = true;
    _actionError = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final created = await _apiService.create(data);
      _isActionRunning = false;
      await loadDrivers();
      return created;
    } on ApiException catch (e) {
      _isActionRunning = false;
      _actionError = e.userFriendlyMessage;
      _fieldErrors = e.fieldErrors;
      notifyListeners();
      return null;
    } catch (e) {
      _isActionRunning = false;
      _actionError = 'Failed to create driver: $e';
      notifyListeners();
      return null;
    }
  }

  Future<Driver?> updateDriver(int id, Map<String, dynamic> data) async {
    _isActionRunning = true;
    _actionError = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final updated = await _apiService.update(id, data);
      _selectedDriver = updated;
      _isActionRunning = false;
      await loadDrivers();
      return updated;
    } on ApiException catch (e) {
      _isActionRunning = false;
      _actionError = e.userFriendlyMessage;
      _fieldErrors = e.fieldErrors;
      notifyListeners();
      return null;
    } catch (e) {
      _isActionRunning = false;
      _actionError = 'Failed to update driver: $e';
      notifyListeners();
      return null;
    }
  }
}
