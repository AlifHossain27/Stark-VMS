import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/vehicle_document.dart';
import 'api_client.dart';

class DocumentApiService {
  final ApiClient _api;

  DocumentApiService({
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

  /// GET /api/vehicles/{vehicleId}/documents
  Future<List<VehicleDocument>> getDocuments(int vehicleId) async {
    final response = await _api.get('/api/vehicles/$vehicleId/documents');
    if (response.statusCode == 200) {
      final list = ApiClient.decodeJson(response) as List<dynamic>;
      return list
          .map((item) =>
              VehicleDocument.fromJson(item as Map<String, dynamic>))
          .toList();
    }
    ApiClient.throwForResponse(response);
  }

  /// POST /api/vehicles/{vehicleId}/documents (ADMIN)
  Future<VehicleDocument> create(
    int vehicleId,
    Map<String, dynamic> data,
  ) async {
    final response =
        await _api.post('/api/vehicles/$vehicleId/documents', body: data);
    if (response.statusCode == 201) {
      final res = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return VehicleDocument.fromJson(res);
    }
    ApiClient.throwForResponse(response);
  }

  /// PUT /api/vehicles/{vehicleId}/documents/{id} (ADMIN)
  Future<VehicleDocument> update(
    int vehicleId,
    int documentId,
    Map<String, dynamic> data,
  ) async {
    final response = await _api
        .put('/api/vehicles/$vehicleId/documents/$documentId', body: data);
    if (response.statusCode == 200) {
      final res = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return VehicleDocument.fromJson(res);
    }
    ApiClient.throwForResponse(response);
  }

  /// DELETE /api/vehicles/{vehicleId}/documents/{id} (ADMIN)
  Future<void> delete(int vehicleId, int documentId) async {
    final response =
        await _api.delete('/api/vehicles/$vehicleId/documents/$documentId');
    if (response.statusCode == 204) {
      return;
    }
    ApiClient.throwForResponse(response);
  }
}
