import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../models/auth_response.dart';
import '../models/user.dart';
import 'api_client.dart';
import 'api_exception.dart';

class AuthApiService {
  static const String _defaultBaseUrl = 'http://localhost:8080';

  final String baseUrl;
  final http.Client client;
  final void Function(bool isSlow)? onSlowStateChanged;

  AuthApiService({
    String? baseUrl,
    http.Client? client,
    this.onSlowStateChanged,
  })  : baseUrl = (baseUrl != null && baseUrl.isNotEmpty)
            ? baseUrl
            : (AppConfig.apiBaseUrl.isNotEmpty
                ? AppConfig.apiBaseUrl
                : _defaultBaseUrl),
        client = client ?? http.Client();

  ApiClient get _api => ApiClient(
        baseUrl: baseUrl,
        client: client,
        onSlowStateChanged: onSlowStateChanged,
      );

  /// POST /api/auth/register
  Future<AuthResponse> register({
    required String fullName,
    required String email,
    required String password,
    bool registerAsDriver = false,
  }) async {
    final response = await _api.post(
      '/api/auth/register',
      includeAuth: false,
      body: {
        'fullName': fullName,
        'email': email,
        'password': password,
        'registerAsDriver': registerAsDriver,
      },
    );

    if (response.statusCode == 201) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return AuthResponse.fromJson(data);
    }
    throw ApiException.fromResponseBody(
      response.statusCode,
      response.body,
      headers: response.headers,
    );
  }

  /// POST /api/auth/login
  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async {
    final response = await _api.post(
      '/api/auth/login',
      includeAuth: false,
      body: {
        'email': email,
        'password': password,
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return AuthResponse.fromJson(data);
    }
    throw ApiException.fromResponseBody(
      response.statusCode,
      response.body,
      headers: response.headers,
    );
  }

  /// GET /api/auth/me
  Future<User> getMe(String token) async {
    final authedApi = ApiClient(
      baseUrl: baseUrl,
      client: client,
      tokenGetter: () => token,
      onSlowStateChanged: onSlowStateChanged,
    );
    final response = await authedApi.get('/api/auth/me');

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return User.fromJson(data);
    }
    throw ApiException.fromResponseBody(
      response.statusCode,
      response.body,
      headers: response.headers,
    );
  }
}
