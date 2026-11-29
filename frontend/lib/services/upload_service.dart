import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/app_config.dart';
import '../models/presign_response.dart';
import 'api_client.dart';
import 'api_exception.dart';

class UploadedFileResult {
  final String uploadId;
  final String fileName;
  final int fileSize;
  final String contentType;
  final String? localPreviewUrl;
  final String fileUrl;

  const UploadedFileResult({
    required this.uploadId,
    required this.fileName,
    required this.fileSize,
    required this.contentType,
    this.localPreviewUrl,
    required this.fileUrl,
  });
}

class UploadService {
  final ApiClient _api;
  final http.Client _httpClient;

  UploadService({
    ApiClient? apiClient,
    http.Client? httpClient,
    String? Function()? tokenGetter,
    void Function()? onUnauthorized,
    void Function(bool isSlow)? onSlowStateChanged,
  }) : _api =
           apiClient ??
           ApiClient(
             tokenGetter: tokenGetter,
             onUnauthorized: onUnauthorized,
             onSlowStateChanged: onSlowStateChanged,
           ),
       _httpClient = httpClient ?? http.Client();

  /// Validates file type and size locally before requesting a presigned upload.
  void validateFileLocally({
    required String fileName,
    required int fileSize,
    required String purpose,
  }) {
    final lowerName = fileName.toLowerCase();
    final String extension;
    final dotIndex = lowerName.lastIndexOf('.');
    if (dotIndex != -1) {
      extension = lowerName.substring(dotIndex);
    } else {
      extension = '';
    }

    if (purpose == UploadPurpose.profilePicture) {
      if (fileSize > AppConfig.maxProfilePictureBytes) {
        throw ApiException(
          statusCode: 400,
          message: 'Profile picture must not exceed 2 MB',
        );
      }
      if (extension != '.jpg' && extension != '.jpeg' && extension != '.png') {
        throw ApiException(
          statusCode: 400,
          message: 'Profile picture must be a JPEG or PNG image',
        );
      }
    } else if (purpose == UploadPurpose.licenseDocument ||
        purpose == UploadPurpose.vehicleDocument) {
      final isLicense = purpose == UploadPurpose.licenseDocument;
      final label = isLicense ? 'License document' : 'Document';
      final maxBytes = isLicense
          ? AppConfig.maxLicenseDocumentBytes
          : AppConfig.maxVehicleDocumentBytes;

      if (fileSize > maxBytes) {
        throw ApiException(
          statusCode: 400,
          message: '$label must not exceed 5 MB',
        );
      }
      if (extension != '.pdf' &&
          extension != '.jpg' &&
          extension != '.jpeg' &&
          extension != '.png') {
        throw ApiException(
          statusCode: 400,
          message: '$label must be a PDF, JPEG, or PNG file',
        );
      }
    }
  }

  static String detectContentType(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.png')) return 'image/png';
    return 'image/jpeg';
  }

  /// Request a single-use presigned upload ticket from backend.
  Future<PresignResponse> requestPresign({
    required String purpose,
    required String fileName,
    required int fileSize,
    required String contentType,
  }) async {
    final response = await _api.post(
      '/api/uploads/presign',
      includeAuth: true,
      body: {
        'purpose': purpose,
        'fileName': fileName,
        'fileSize': fileSize,
        'contentType': contentType,
      },
    );

    if (response.statusCode == 200) {
      final data = ApiClient.decodeJson(response) as Map<String, dynamic>;
      return PresignResponse.fromJson(data);
    }
    ApiClient.throwForResponse(response);
  }

  /// Uploads bytes directly to the presigned upload URL.
  Future<UploadedFileResult> uploadFile({
    required String purpose,
    required String fileName,
    required Uint8List bytes,
  }) async {
    final fileSize = bytes.length;
    final contentType = detectContentType(fileName);

    validateFileLocally(
      fileName: fileName,
      fileSize: fileSize,
      purpose: purpose,
    );

    final presign = await requestPresign(
      purpose: purpose,
      fileName: fileName,
      fileSize: fileSize,
      contentType: contentType,
    );

    final uri = Uri.parse(presign.uploadUrl);
    final mediaType = MediaType.parse(contentType);

    // UploadThing v7 expects PUT with multipart/form-data and a `file` part.
    // Keep the method from the presign response so the backend stays in control.
    final request = http.MultipartRequest(presign.method.toUpperCase(), uri);
    request.headers.addAll(presign.headers);
    if (presign.fields != null) {
      request.fields.addAll(presign.fields!);
    }
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: fileName,
        contentType: mediaType,
      ),
    );

    try {
      final streamedResponse = await _httpClient
          .send(request)
          .timeout(AppConfig.requestTimeout);
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return UploadedFileResult(
          uploadId: presign.uploadId,
          fileName: fileName,
          fileSize: fileSize,
          contentType: contentType,
          fileUrl: presign.fileUrl,
        );
      }

      if (response.statusCode == 429) {
        throw ApiException(
          statusCode: 429,
          code: 'UPLOAD_LIMIT',
          message: 'Upload rate limit reached. Please try again later.',
        );
      }

      throw ApiException(
        statusCode: response.statusCode,
        code: 'STORAGE_ERROR',
        message:
            'Direct upload to storage provider failed (${response.statusCode})',
      );
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(
        statusCode: 0,
        message: 'Failed to upload file bytes: $e',
      );
    }
  }
}
