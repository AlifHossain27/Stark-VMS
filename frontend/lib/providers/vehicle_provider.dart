import 'dart:async';
import 'package:flutter/foundation.dart';

import '../models/page_response.dart';
import '../models/vehicle.dart';
import '../services/api_exception.dart';
import '../services/vehicle_api_service.dart';

class VehicleProvider with ChangeNotifier {
  final VehicleApiService _apiService;

  PageResponse<Vehicle> _pagedVehicles = PageResponse.empty();
  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  Map<String, String> _fieldErrors = const {};

  // Filters & Pagination
  String _searchQuery = '';
  String? _status;
  String? _vehicleType;
  String? _company;
  bool? _driverAssigned;
  String? _documentAlert;

  int _page = 0;
  int _size = 10;
  String _sort = 'createdAt,desc';

  Timer? _debounceTimer;

  VehicleProvider({VehicleApiService? apiService})
      : _apiService = apiService ?? VehicleApiService();

  PageResponse<Vehicle> get pagedVehicles => _pagedVehicles;
  List<Vehicle> get vehicles => _pagedVehicles.content;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  bool get hasError => _errorMessage != null;
  Map<String, String> get fieldErrors => _fieldErrors;

  String get searchQuery => _searchQuery;
  String? get status => _status;
  String? get vehicleType => _vehicleType;
  String? get company => _company;
  bool? get driverAssigned => _driverAssigned;
  String? get documentAlert => _documentAlert;

  int get page => _page;
  int get size => _size;
  String get sort => _sort;

  int get activeFiltersCount {
    int count = 0;
    if (_status != null && _status!.isNotEmpty) count++;
    if (_vehicleType != null && _vehicleType!.isNotEmpty) count++;
    if (_company != null && _company!.isNotEmpty) count++;
    if (_driverAssigned != null) count++;
    if (_documentAlert != null && _documentAlert!.isNotEmpty) count++;
    return count;
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  void clearErrors() {
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _page = 0;
      fetchVehicles();
    });
  }

  void setStatusFilter(String? newStatus) {
    if (_status == newStatus) return;
    _status = newStatus;
    _page = 0;
    fetchVehicles();
  }

  void setVehicleTypeFilter(String? newType) {
    if (_vehicleType == newType) return;
    _vehicleType = newType;
    _page = 0;
    fetchVehicles();
  }

  void setCompanyFilter(String? newCompany) {
    if (_company == newCompany) return;
    _company = newCompany;
    _page = 0;
    fetchVehicles();
  }

  void setDriverAssignedFilter(bool? assigned) {
    if (_driverAssigned == assigned) return;
    _driverAssigned = assigned;
    _page = 0;
    fetchVehicles();
  }

  void setDocumentAlertFilter(String? alert) {
    if (_documentAlert == alert) return;
    _documentAlert = alert;
    _page = 0;
    fetchVehicles();
  }

  void resetFilters() {
    _searchQuery = '';
    _status = null;
    _vehicleType = null;
    _company = null;
    _driverAssigned = null;
    _documentAlert = null;
    _page = 0;
    fetchVehicles();
  }

  void applyPreset({
    String? status,
    String? vehicleType,
    String? company,
    bool? driverAssigned,
    String? documentAlert,
  }) {
    _status = status;
    _vehicleType = vehicleType;
    _company = company;
    _driverAssigned = driverAssigned;
    _documentAlert = documentAlert;
    _page = 0;
    fetchVehicles();
  }

  void setPage(int newPage) {
    if (_page == newPage) return;
    _page = newPage;
    fetchVehicles();
  }

  void setPageSize(int newSize) {
    if (_size == newSize) return;
    _size = newSize;
    _page = 0;
    fetchVehicles();
  }

  void setSort(String newSort) {
    if (_sort == newSort) return;
    _sort = newSort;
    _page = 0;
    fetchVehicles();
  }

  /// Loads vehicles with current filters and pagination from the backend.
  Future<void> fetchVehicles() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _pagedVehicles = await _apiService.getVehicles(
        q: _searchQuery,
        status: _status,
        vehicleType: _vehicleType,
        company: _company,
        driverAssigned: _driverAssigned,
        documentAlert: _documentAlert,
        page: _page,
        size: _size,
        sort: _sort,
      );
    } on ApiException catch (e) {
      _errorMessage = e.userFriendlyMessage;
    } catch (e) {
      _errorMessage = 'An unexpected error occurred: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Quick status update (PATCH /api/vehicles/{id}/status)
  Future<bool> patchVehicleStatus(int id, String newStatus) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = await _apiService.patchStatus(id, newStatus);
      // Update in memory if present in current page
      final list = List<Vehicle>.from(_pagedVehicles.content);
      final idx = list.indexWhere((v) => v.id == id);
      if (idx != -1) {
        list[idx] = updated;
        _pagedVehicles = _pagedVehicles.copyWith(content: list);
      }
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.userFriendlyMessage;
      return false;
    } catch (e) {
      _errorMessage = 'Failed to update vehicle status: $e';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Creates a vehicle and immediately refreshes the vehicle list from the server.
  Future<Vehicle> createVehicle(Map<String, dynamic> vehicleData) async {
    _isSaving = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final created = await _apiService.create(vehicleData);
      await fetchVehicles();
      return created;
    } on ApiException catch (e) {
      _fieldErrors = e.fieldErrors;
      _errorMessage = e.userFriendlyMessage;
      rethrow;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Updates an existing vehicle and immediately refreshes the vehicle list from the server.
  Future<Vehicle> updateVehicle(int id, Map<String, dynamic> vehicleData) async {
    _isSaving = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final updated = await _apiService.update(id, vehicleData);
      await fetchVehicles();
      return updated;
    } on ApiException catch (e) {
      _fieldErrors = e.fieldErrors;
      _errorMessage = e.userFriendlyMessage;
      rethrow;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Deletes a vehicle and immediately refreshes the vehicle list from the server.
  Future<void> deleteVehicle(int id) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _apiService.delete(id);
      await fetchVehicles();
    } on ApiException catch (e) {
      _errorMessage = e.userFriendlyMessage;
      rethrow;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}
