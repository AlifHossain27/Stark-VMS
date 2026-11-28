import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import 'api_exception.dart';

/// Shared HTTP client wrapper handling bearer auth, 60s timeouts,
/// slow-request ("waking up") notifications, 401 session expiry, and error mapping.
class ApiClient {
  static const String _defaultBaseUrl = 'http://localhost:8080';

  final String baseUrl;
  final http.Client client;
  final String? Function()? tokenGetter;
  final VoidCallback? onUnauthorized;
  final void Function(bool isSlow)? onSlowStateChanged;

  int _inFlightSlowRequests = 0;

  ApiClient({
    String? baseUrl,
    http.Client? client,
    this.tokenGetter,
    this.onUnauthorized,
    this.onSlowStateChanged,
  })  : baseUrl = (baseUrl != null && baseUrl.isNotEmpty)
            ? baseUrl
            : (AppConfig.apiBaseUrl.isNotEmpty
                ? AppConfig.apiBaseUrl
                : _defaultBaseUrl),
        client = client ?? http.Client();

  Map<String, String> buildHeaders({bool includeAuth = true}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (includeAuth) {
      final token = tokenGetter?.call();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  Uri buildUri(String path, [Map<String, String?>? queryParameters]) {
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$cleanPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri;
    }
    final filtered = <String, String>{};
    queryParameters.forEach((key, value) {
      if (value != null && value.isNotEmpty) {
        filtered[key] = value;
      }
    });
    if (filtered.isEmpty) return uri;
    return uri.replace(queryParameters: filtered);
  }

  Future<http.Response> get(
    String path, {
    Map<String, String?>? queryParameters,
    bool includeAuth = true,
  }) {
    return _send(
      () => client.get(
        buildUri(path, queryParameters),
        headers: buildHeaders(includeAuth: includeAuth),
      ),
      includeAuth: includeAuth,
    );
  }

  Future<http.Response> post(
    String path, {
    Object? body,
    bool includeAuth = true,
  }) {
    return _send(
      () => client.post(
        buildUri(path),
        headers: buildHeaders(includeAuth: includeAuth),
        body: body != null ? jsonEncode(body) : null,
      ),
      includeAuth: includeAuth,
    );
  }

  Future<http.Response> put(
    String path, {
    Object? body,
    bool includeAuth = true,
  }) {
    return _send(
      () => client.put(
        buildUri(path),
        headers: buildHeaders(includeAuth: includeAuth),
        body: body != null ? jsonEncode(body) : null,
      ),
      includeAuth: includeAuth,
    );
  }

  Future<http.Response> patch(
    String path, {
    Object? body,
    bool includeAuth = true,
  }) {
    return _send(
      () => client.patch(
        buildUri(path),
        headers: buildHeaders(includeAuth: includeAuth),
        body: body != null ? jsonEncode(body) : null,
      ),
      includeAuth: includeAuth,
    );
  }

  Future<http.Response> delete(
    String path, {
    bool includeAuth = true,
  }) {
    return _send(
      () => client.delete(
        buildUri(path),
        headers: buildHeaders(includeAuth: includeAuth),
      ),
      includeAuth: includeAuth,
    );
  }

  Future<http.Response> _send(
    Future<http.Response> Function() requestFn, {
    required bool includeAuth,
  }) async {
    bool markedSlow = false;
    Timer? slowTimer;

    if (onSlowStateChanged != null) {
      slowTimer = Timer(AppConfig.slowRequestThreshold, () {
        markedSlow = true;
        _inFlightSlowRequests++;
        if (_inFlightSlowRequests == 1) {
          onSlowStateChanged?.call(true);
        }
      });
    }

    try {
      final response = await requestFn().timeout(AppConfig.requestTimeout);

      if (response.statusCode == 401 && includeAuth) {
        onUnauthorized?.call();
      }

      return response;
    } on TimeoutException {
      throw ApiException(
        statusCode: 0,
        message: 'Request timed out. The server may be waking up, please try again.',
      );
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(
        statusCode: 0,
        message: 'Network error: Unable to connect to server ($e)',
      );
    } finally {
      slowTimer?.cancel();
      if (markedSlow) {
        _inFlightSlowRequests = (_inFlightSlowRequests - 1).clamp(0, 999);
        if (_inFlightSlowRequests == 0) {
          onSlowStateChanged?.call(false);
        }
      }
    }
  }

  static dynamic decodeJson(http.Response response) {
    if (response.body.isEmpty) return null;
    return jsonDecode(response.body);
  }

  static Never throwForResponse(http.Response response) {
    throw ApiException.fromResponseBody(
      response.statusCode,
      response.body,
      headers: response.headers,
    );
  }
}
