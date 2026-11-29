class UploadPurpose {
  static const String profilePicture = 'PROFILE_PICTURE';
  static const String licenseDocument = 'LICENSE_DOCUMENT';
  static const String vehicleDocument = 'VEHICLE_DOCUMENT';
}

class PresignResponse {
  final String uploadId;
  final String uploadUrl;
  final String method;
  final Map<String, String> headers;
  final Map<String, String>? fields;
  final String fileUrl;
  final DateTime? expiresAt;

  const PresignResponse({
    required this.uploadId,
    required this.uploadUrl,
    required this.method,
    required this.headers,
    this.fields,
    required this.fileUrl,
    this.expiresAt,
  });

  factory PresignResponse.fromJson(Map<String, dynamic> json) {
    final rawHeaders = json['headers'] as Map<String, dynamic>?;
    final parsedHeaders = <String, String>{};
    rawHeaders?.forEach((k, v) {
      if (v != null) parsedHeaders[k] = v.toString();
    });

    final rawFields = json['fields'] as Map<String, dynamic>?;
    Map<String, String>? parsedFields;
    if (rawFields != null) {
      parsedFields = {};
      rawFields.forEach((k, v) {
        if (v != null) parsedFields![k] = v.toString();
      });
    }

    return PresignResponse(
      uploadId: json['uploadId'] as String,
      uploadUrl: json['uploadUrl'] as String,
      method: (json['method'] as String? ?? 'PUT').toUpperCase(),
      headers: parsedHeaders,
      fields: parsedFields,
      fileUrl: json['fileUrl'] as String? ?? '',
      expiresAt: json['expiresAt'] != null
          ? DateTime.tryParse(json['expiresAt'] as String)
          : null,
    );
  }
}
