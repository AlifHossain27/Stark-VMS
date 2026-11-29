import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/alert.dart';
import '../models/alert_counts.dart';
import '../models/page_response.dart';
import '../services/alert_api_service.dart';
import '../services/api_exception.dart';

class AlertsProvider extends ChangeNotifier {
  static const String typeAll = 'ALL';

  final AlertApiService _apiService;

  PageResponse<AlertItem> _alertsPage = PageResponse.empty();
  bool _isLoading = false;
  String? _errorMessage;

  AlertCounts _counts = AlertCounts.empty;
  String? _countsForUserKey;
  bool _isCountsLoading = false;
  String? _countsErrorMessage;

  String _status = 'EXPIRING_SOON'; // 'EXPIRED' or 'EXPIRING_SOON'
  String _type = typeAll; // 'ALL', 'DOCUMENT' or 'DRIVER_LICENSE'
  String _searchQuery = '';
  int _page = 0;
  int _size = 10;
  final String _sort = 'expiryDate,asc';
  Timer? _debounceTimer;

  AlertsProvider({AlertApiService? apiService})
      : _apiService = apiService ?? AlertApiService();

  PageResponse<AlertItem> get alertsPage => _alertsPage;
  List<AlertItem> get alerts => _alertsPage.content;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  AlertCounts get counts => _counts;
  bool get isCountsLoading => _isCountsLoading;
  String? get countsErrorMessage => _countsErrorMessage;

  String get status => _status;
  String get type => _type;
  String get searchQuery => _searchQuery;
  int get page => _page;
  int get size => _size;

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  /// The shell calls this for an ADMIN or DRIVER so the sidebar can show counts
  /// without waiting for the alerts page to be opened. The backend applies the
  /// same ownership scope to counts and to the paged list.
  void ensureCountsFor(String userKey) {
    if (_countsForUserKey == userKey) return;
    _countsForUserKey = userKey;
    fetchCounts(force: true);
  }

  void clearCounts() {
    _countsForUserKey = null;
    if (_counts.isEmpty && !_isCountsLoading) return;
    _counts = AlertCounts.empty;
    _isCountsLoading = false;
    _countsErrorMessage = null;
    Future.microtask(notifyListeners);
  }

  Future<void> fetchCounts({bool force = false}) async {
    if (!force && (_countsForUserKey != null || _isCountsLoading)) return;

    // Do not notify here: the shell calls this from build(), and notifying
    // synchronously would mark its provider ancestor dirty during build.
    _isCountsLoading = true;

    try {
      _counts = await _apiService.getAlertCounts();
      _countsErrorMessage = null;
    } on ApiException catch (e) {
      _countsErrorMessage = e.userFriendlyMessage;
    } catch (e) {
      _countsErrorMessage = 'Failed to load alert counts: $e';
    } finally {
      _isCountsLoading = false;
      notifyListeners();
    }
  }

  void setStatus(String newStatus) {
    if (_status == newStatus) return;
    _status = newStatus;
    _page = 0;
    fetchAlerts();
  }

  void setType(String newType) {
    if (_type == newType) return;
    _type = newType;
    _page = 0;
    fetchAlerts();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _page = 0;
      fetchAlerts();
    });
  }

  void clearSearch() {
    if (_searchQuery.isEmpty && _debounceTimer == null) return;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _searchQuery = '';
    _page = 0;
    fetchAlerts();
  }

  void setPage(int newPage) {
    if (_page == newPage) return;
    _page = newPage;
    fetchAlerts();
  }

  void setPageSize(int newSize) {
    if (_size == newSize) return;
    _size = newSize;
    _page = 0;
    fetchAlerts();
  }

  Future<void> fetchAlerts() async {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _alertsPage = await _apiService.getAlerts(
        status: _status,
        type: _type == typeAll ? null : _type,
        q: _searchQuery.trim().isEmpty ? null : _searchQuery.trim(),
        page: _page,
        size: _size,
        sort: _sort,
      );
    } on ApiException catch (e) {
      _errorMessage = e.userFriendlyMessage;
    } catch (e) {
      _errorMessage = 'Failed to load alerts: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }

    await fetchCounts(force: true);
  }
}
