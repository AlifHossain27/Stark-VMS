import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/alert.dart';
import '../models/alert_counts.dart';
import '../models/page_response.dart';
import 'api_client.dart';

class AlertApiService {
  final ApiClient _api;

  AlertApiService({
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

  /// GET /api/alerts (ADMIN) - vehicle documents and driver licenses.
  Future<PageResponse<AlertItem>> getAlerts({
    String? status,
    String? type,
    String? q,
    int page = 0,
    int size = 10,
    String sort = 'expiryDate,asc',
  }) async {
    final params = <String, String?>{
      'page': page.toString(),
      'size': size.toString(),
      'sort': sort,
      if (status != null && status.isNotEmpty) 'status': status,
      if (type != null && type.isNotEmpty) 'type': type,
      if (q != null && q.isNotEmpty) 'q': q,
    };

    final response = await _api.get('/api/alerts', queryParameters: params);
    if (response.statusCode == 200) {
      final json = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return PageResponse.fromJson(json, AlertItem.fromJson);
    }
    ApiClient.throwForResponse(response);
  }

  /// GET /api/alerts/counts (ADMIN) - sidebar badge totals.
  Future<AlertCounts> getAlertCounts() async {
    final response = await _api.get('/api/alerts/counts');
    if (response.statusCode == 200) {
      final json = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return AlertCounts.fromJson(json);
    }
    ApiClient.throwForResponse(response);
  }
}
