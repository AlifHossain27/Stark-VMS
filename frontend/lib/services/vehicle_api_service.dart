import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/page_response.dart';
import '../models/vehicle.dart';
import 'api_client.dart';

class VehicleApiService {
  final ApiClient _api;

  VehicleApiService({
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

  /// GET /api/vehicles (paged)
  Future<PageResponse<Vehicle>> getVehicles({
    String? q,
    String? status,
    String? vehicleType,
    String? company,
    bool? driverAssigned,
    String? documentAlert,
    int page = 0,
    int size = 10,
    String sort = 'createdAt,desc',
  }) async {
    final params = <String, String?>{
      'page': page.toString(),
      'size': size.toString(),
      'sort': sort,
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      if (status != null && status.isNotEmpty) 'status': status,
      if (vehicleType != null && vehicleType.isNotEmpty)
        'vehicleType': vehicleType,
      if (company != null && company.trim().isNotEmpty)
        'company': company.trim(),
      if (driverAssigned != null) 'driverAssigned': driverAssigned.toString(),
      if (documentAlert != null && documentAlert.isNotEmpty)
        'documentAlert': documentAlert,
    };

    final response = await _api.get('/api/vehicles', queryParameters: params);
    if (response.statusCode == 200) {
      final json = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return PageResponse.fromJson(json, Vehicle.fromJson);
    }
    ApiClient.throwForResponse(response);
  }

  /// Backward-compatible helper for tests or simple lists
  Future<List<Vehicle>> getAll() async {
    final paged = await getVehicles(size: 100);
    return paged.content;
  }

  /// GET /api/vehicles/{id}
  Future<Vehicle> getById(int id) async {
    final response = await _api.get('/api/vehicles/$id');
    if (response.statusCode == 200) {
      final data = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return Vehicle.fromJson(data);
    }
    ApiClient.throwForResponse(response);
  }

  /// POST /api/vehicles
  Future<Vehicle> create(Map<String, dynamic> vehicleData) async {
    final response = await _api.post('/api/vehicles', body: vehicleData);
    if (response.statusCode == 201) {
      final data = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return Vehicle.fromJson(data);
    }
    ApiClient.throwForResponse(response);
  }

  /// PUT /api/vehicles/{id}
  Future<Vehicle> update(int id, Map<String, dynamic> vehicleData) async {
    final response = await _api.put('/api/vehicles/$id', body: vehicleData);
    if (response.statusCode == 200) {
      final data = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return Vehicle.fromJson(data);
    }
    ApiClient.throwForResponse(response);
  }

  /// PATCH /api/vehicles/{id}/status (ADMIN only)
  Future<Vehicle> patchStatus(int id, String status) async {
    final response = await _api.patch(
      '/api/vehicles/$id/status',
      body: {'status': status},
    );
    if (response.statusCode == 200) {
      final data = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return Vehicle.fromJson(data);
    }
    ApiClient.throwForResponse(response);
  }

  /// DELETE /api/vehicles/{id}
  Future<void> delete(int id) async {
    final response = await _api.delete('/api/vehicles/$id');
    if (response.statusCode == 204) {
      return;
    }
    ApiClient.throwForResponse(response);
  }
}
