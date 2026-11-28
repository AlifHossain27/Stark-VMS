import 'package:flutter/foundation.dart';

import '../models/page_response.dart';
import '../models/vehicle_document.dart';
import '../services/alert_api_service.dart';
import '../services/api_exception.dart';

class AlertsProvider extends ChangeNotifier {
  final AlertApiService _apiService;

  PageResponse<VehicleDocument> _alertsPage = PageResponse.empty();
  bool _isLoading = false;
  String? _errorMessage;

  String _status = 'EXPIRED'; // 'EXPIRED' or 'EXPIRING_SOON'
  int _page = 0;
  int _size = 10;
  final String _sort = 'expiryDate,asc';

  AlertsProvider({AlertApiService? apiService})
      : _apiService = apiService ?? AlertApiService();

  PageResponse<VehicleDocument> get alertsPage => _alertsPage;
  List<VehicleDocument> get alerts => _alertsPage.content;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  String get status => _status;
  int get page => _page;
  int get size => _size;

  void setStatus(String newStatus) {
    if (_status == newStatus) return;
    _status = newStatus;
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
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _alertsPage = await _apiService.getAlerts(
        status: _status,
        page: _page,
        size: _size,
        sort: _sort,
      );
    } on ApiException catch (e) {
      _errorMessage = e.userFriendlyMessage;
    } catch (e) {
      _errorMessage = 'Failed to load document alerts: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
