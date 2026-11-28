import 'dart:convert';

class ApiException implements Exception {
  final int statusCode;
  final String message;
  final String? code;
  final Map<String, String> fieldErrors;
  final int? retryAfterSeconds;

  ApiException({
    required this.statusCode,
    required this.message,
    this.code,
    this.fieldErrors = const {},
    this.retryAfterSeconds,
  });

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isConflict => statusCode == 409;
  bool get isRateLimited => statusCode == 429;
  bool get isNetworkError => statusCode == 0;

  String get userFriendlyMessage {
    if (isForbidden) {
      return 'You do not have permission to perform this action.';
    }
    if (isUnauthorized) {
      return 'Your session has expired. Please sign in again.';
    }
    if (isRateLimited || code == 'UPLOAD_LIMIT') {
      if (retryAfterSeconds != null && retryAfterSeconds! > 0) {
        return 'Too many requests. Please try again in ${retryAfterSeconds}s.';
      }
      return 'Too many requests. Please try again later.';
    }
    if (code == 'STORAGE_ERROR' || statusCode == 502) {
      return 'File storage service is temporarily unavailable. Please try again.';
    }
    if (code == 'UPLOAD_INVALID') {
      return 'Your uploaded file ticket expired or is invalid. Please upload the file again.';
    }
    return message;
  }

  factory ApiException.fromResponseBody(
    int statusCode,
    String responseBody, {
    Map<String, String>? headers,
  }) {
    int? retryAfter;
    if (headers != null) {
      final rawRetry = headers['retry-after'] ?? headers['Retry-After'];
      if (rawRetry != null) {
        retryAfter = int.tryParse(rawRetry.trim());
      }
    }

    try {
      final decoded = jsonDecode(responseBody);
      if (decoded is Map<String, dynamic>) {
        final message = decoded['message'] as String? ?? 'An error occurred';
        final code = decoded['code'] as String?;
        final rawFieldErrors = decoded['fieldErrors'];
        final Map<String, String> fieldErrors = {};

        if (rawFieldErrors is Map) {
          rawFieldErrors.forEach((key, value) {
            if (key != null && value != null) {
              fieldErrors[key.toString()] = value.toString();
            }
          });
        }

        retryAfter ??= (decoded['retryAfterSeconds'] as num?)?.toInt();

        return ApiException(
          statusCode: statusCode,
          message: message,
          code: code,
          fieldErrors: fieldErrors,
          retryAfterSeconds: retryAfter,
        );
      }
    } catch (_) {
      // Body was not JSON or failed to parse
    }

    return ApiException(
      statusCode: statusCode,
      message: statusCode == 403
          ? 'You do not have permission to perform this action.'
          : 'Server returned error status $statusCode',
      fieldErrors: const {},
      retryAfterSeconds: retryAfter,
    );
  }

  @override
  String toString() =>
      'ApiException(status: $statusCode, code: $code, message: $message, fieldErrors: $fieldErrors)';
}
