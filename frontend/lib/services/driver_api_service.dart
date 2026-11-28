import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/driver.dart';
import '../models/page_response.dart';
import 'api_client.dart';

class DriverApiService {
  final ApiClient _api;

  DriverApiService({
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

  /// GET /api/drivers/me (DRIVER only)
  Future<Driver> getMe() async {
    final response = await _api.get('/api/drivers/me');
    if (response.statusCode == 200) {
      final data = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return Driver.fromJson(data);
    }
    ApiClient.throwForResponse(response);
  }

  /// PUT /api/drivers/me (DRIVER only)
  Future<Driver> updateMe(Map<String, dynamic> data) async {
    final response = await _api.put('/api/drivers/me', body: data);
    if (response.statusCode == 200) {
      final res = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return Driver.fromJson(res);
    }
    ApiClient.throwForResponse(response);
  }

  /// GET /api/drivers (ADMIN paged)
  Future<PageResponse<Driver>> getDrivers({
    String? q,
    String? verificationStatus,
    bool? available,
    int page = 0,
    int size = 10,
    String sort = 'submittedAt,desc',
  }) async {
    final params = <String, String?>{
      'page': page.toString(),
      'size': size.toString(),
      'sort': sort,
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      if (verificationStatus != null && verificationStatus.isNotEmpty)
        'verificationStatus': verificationStatus,
      if (available != null) 'available': available.toString(),
    };

    final response = await _api.get('/api/drivers', queryParameters: params);
    if (response.statusCode == 200) {
      final json = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return PageResponse.fromJson(json, Driver.fromJson);
    }
    ApiClient.throwForResponse(response);
  }

  /// GET /api/drivers/verified (ADMIN compact list capped at 500)
  Future<List<DriverOption>> getVerifiedDrivers() async {
    final response = await _api.get('/api/drivers/verified');
    if (response.statusCode == 200) {
      final list = ApiClient.decodeJson(response) as List<dynamic>;
      return list
          .map((item) => DriverOption.fromJson(item as Map<String, dynamic>))
          .toList();
    }
    ApiClient.throwForResponse(response);
  }

  /// GET /api/drivers/{id} (ADMIN)
  Future<Driver> getById(int id) async {
    final response = await _api.get('/api/drivers/$id');
    if (response.statusCode == 200) {
      final data = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return Driver.fromJson(data);
    }
    ApiClient.throwForResponse(response);
  }

  /// POST /api/drivers (ADMIN create without login account)
  Future<Driver> create(Map<String, dynamic> data) async {
    final response = await _api.post('/api/drivers', body: data);
    if (response.statusCode == 201) {
      final res = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return Driver.fromJson(res);
    }
    ApiClient.throwForResponse(response);
  }

  /// PUT /api/drivers/{id} (ADMIN update)
  Future<Driver> update(int id, Map<String, dynamic> data) async {
    final response = await _api.put('/api/drivers/$id', body: data);
    if (response.statusCode == 200) {
      final res = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return Driver.fromJson(res);
    }
    ApiClient.throwForResponse(response);
  }

  /// POST /api/drivers/{id}/verify (ADMIN)
  Future<Driver> verify(int id) async {
    final response = await _api.post('/api/drivers/$id/verify');
    if (response.statusCode == 200) {
      final res = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return Driver.fromJson(res);
    }
    ApiClient.throwForResponse(response);
  }

  /// POST /api/drivers/{id}/reject (ADMIN)
  Future<Driver> reject(int id, String reason) async {
    final response = await _api.post(
      '/api/drivers/$id/reject',
      body: {'reason': reason.trim()},
    );
    if (response.statusCode == 200) {
      final res = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return Driver.fromJson(res);
    }
    ApiClient.throwForResponse(response);
  }

  /// DELETE /api/drivers/{id} (ADMIN)
  Future<void> delete(int id) async {
    final response = await _api.delete('/api/drivers/$id');
    if (response.statusCode == 204) {
      return;
    }
    ApiClient.throwForResponse(response);
  }
}
