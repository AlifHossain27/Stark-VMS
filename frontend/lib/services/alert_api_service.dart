import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/page_response.dart';
import '../models/vehicle_document.dart';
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

  /// GET /api/documents/alerts (ADMIN, USER)
  Future<PageResponse<VehicleDocument>> getAlerts({
    String? status,
    int page = 0,
    int size = 10,
    String sort = 'expiryDate,asc',
  }) async {
    final params = <String, String?>{
      'page': page.toString(),
      'size': size.toString(),
      'sort': sort,
      if (status != null && status.isNotEmpty) 'status': status,
    };

    final response =
        await _api.get('/api/documents/alerts', queryParameters: params);
    if (response.statusCode == 200) {
      final json = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return PageResponse.fromJson(json, VehicleDocument.fromJson);
    }
    ApiClient.throwForResponse(response);
  }
}
