import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/dashboard_summary.dart';
import 'api_client.dart';

class DashboardApiService {
  final ApiClient _api;

  DashboardApiService({
    String? baseUrl,
    http.Client? client,
    String? Function()? tokenGetter,
    VoidCallback? onUnauthorized,
    void Function(bool isSlow)? onSlowStateChanged,
  }) : _api = ApiClient(
          baseUrl: baseUrl,
          client: client,
          tokenGetter: tokenGetter,
          onUnauthorized: onUnauthorized,
          onSlowStateChanged: onSlowStateChanged,
        );

  /// GET /api/dashboard/summary (ADMIN, USER)
  Future<DashboardSummary> getSummary() async {
    final response = await _api.get('/api/dashboard/summary');
    if (response.statusCode == 200) {
      final json = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return DashboardSummary.fromJson(json);
    }
    ApiClient.throwForResponse(response);
  }
}
