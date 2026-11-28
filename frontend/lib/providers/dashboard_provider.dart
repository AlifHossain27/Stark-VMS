import 'package:flutter/foundation.dart';

import '../models/dashboard_summary.dart';
import '../services/api_exception.dart';
import '../services/dashboard_api_service.dart';

class DashboardProvider extends ChangeNotifier {
  final DashboardApiService _apiService;

  DashboardSummary? _summary;
  bool _isLoading = false;
  String? _errorMessage;

  DashboardProvider({DashboardApiService? apiService})
      : _apiService = apiService ?? DashboardApiService();

  DashboardSummary? get summary => _summary;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadDashboard() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _summary = await _apiService.getSummary();
    } on ApiException catch (e) {
      _errorMessage = e.userFriendlyMessage;
    } catch (e) {
      _errorMessage = 'Failed to load dashboard data: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
