import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/maintenance_record.dart';
import '../models/page_response.dart';
import 'api_client.dart';

class MaintenanceApiService {
  final ApiClient _api;

  MaintenanceApiService({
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

  /// GET /api/vehicles/{vehicleId}/maintenance (paged history)
  Future<PageResponse<MaintenanceRecord>> getMaintenanceRecords(
    int vehicleId, {
    String? maintenanceType,
    String? from,
    String? to,
    int page = 0,
    int size = 10,
    String sort = 'serviceDate,desc',
  }) async {
    final params = <String, String?>{
      'page': page.toString(),
      'size': size.toString(),
      'sort': sort,
      if (maintenanceType != null && maintenanceType.isNotEmpty)
        'maintenanceType': maintenanceType,
      if (from != null && from.isNotEmpty) 'from': from,
      if (to != null && to.isNotEmpty) 'to': to,
    };

    final response = await _api.get(
      '/api/vehicles/$vehicleId/maintenance',
      queryParameters: params,
    );
    if (response.statusCode == 200) {
      final json = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return PageResponse.fromJson(json, MaintenanceRecord.fromJson);
    }
    ApiClient.throwForResponse(response);
  }

  /// GET /api/vehicles/{vehicleId}/maintenance/summary
  Future<MaintenanceSummary> getSummary(int vehicleId) async {
    final response =
        await _api.get('/api/vehicles/$vehicleId/maintenance/summary');
    if (response.statusCode == 200) {
      final json = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return MaintenanceSummary.fromJson(json);
    }
    ApiClient.throwForResponse(response);
  }

  /// GET /api/vehicles/{vehicleId}/maintenance/{id}
  Future<MaintenanceRecord> getById(int vehicleId, int id) async {
    final response =
        await _api.get('/api/vehicles/$vehicleId/maintenance/$id');
    if (response.statusCode == 200) {
      final json = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return MaintenanceRecord.fromJson(json);
    }
    ApiClient.throwForResponse(response);
  }

  /// POST /api/vehicles/{vehicleId}/maintenance (ADMIN, DRIVER assigned only)
  Future<MaintenanceRecord> create(
    int vehicleId,
    Map<String, dynamic> data,
  ) async {
    final response =
        await _api.post('/api/vehicles/$vehicleId/maintenance', body: data);
    if (response.statusCode == 201) {
      final json = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return MaintenanceRecord.fromJson(json);
    }
    ApiClient.throwForResponse(response);
  }

  /// PUT /api/vehicles/{vehicleId}/maintenance/{id} (ADMIN, DRIVER assigned only)
  Future<MaintenanceRecord> update(
    int vehicleId,
    int id,
    Map<String, dynamic> data,
  ) async {
    final response =
        await _api.put('/api/vehicles/$vehicleId/maintenance/$id', body: data);
    if (response.statusCode == 200) {
      final json = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return MaintenanceRecord.fromJson(json);
    }
    ApiClient.throwForResponse(response);
  }

  /// DELETE /api/vehicles/{vehicleId}/maintenance/{id} (ADMIN)
  Future<void> delete(int vehicleId, int id) async {
    final response =
        await _api.delete('/api/vehicles/$vehicleId/maintenance/$id');
    if (response.statusCode == 204) {
      return;
    }
    ApiClient.throwForResponse(response);
  }
}
