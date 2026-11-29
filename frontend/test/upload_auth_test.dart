import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/driver.dart';
import 'package:frontend/models/presign_response.dart';
import 'package:frontend/services/api_client.dart';
import 'package:frontend/services/api_exception.dart';
import 'package:frontend/services/upload_service.dart';
import 'package:frontend/widgets/upload_field.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

void main() {
  test(
    'presign sends the bearer token and multipart upload does not leak it',
    () async {
      http.Request? presignRequest;
      final presignClient = MockClient((request) async {
        presignRequest = request;
        return http.Response(
          jsonEncode({
            'uploadId': 'ticket-1',
            'uploadUrl': 'https://storage.test/upload',
            'method': 'PUT',
            'headers': <String, String>{},
            'fields': null,
            'fileUrl': 'https://storage.test/file.png',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      http.Request? storageRequest;
      final storageClient = MockClient((request) async {
        storageRequest = request;
        return http.Response('', 200);
      });

      final service = UploadService(
        apiClient: ApiClient(
          baseUrl: 'https://backend.test',
          client: presignClient,
          tokenGetter: () => 'signed-token',
        ),
        httpClient: storageClient,
      );

      final bytes = Uint8List.fromList([1, 2, 3, 4]);
      final result = await service.uploadFile(
        purpose: UploadPurpose.profilePicture,
        fileName: 'me.png',
        bytes: bytes,
      );

      expect(presignRequest, isNotNull);
      expect(presignRequest!.headers['Authorization'], 'Bearer signed-token');

      expect(storageRequest, isNotNull);
      expect(storageRequest!.method, 'PUT');
      expect(
        storageRequest!.headers['Content-Type'],
        startsWith('multipart/form-data'),
      );
      final uploadBody = latin1.decode(storageRequest!.bodyBytes);
      expect(uploadBody, contains('name="file"'));
      expect(uploadBody, contains('me.png'));
      expect(uploadBody, contains(String.fromCharCodes(bytes)));
      expect(storageRequest!.headers['Authorization'], isNull);
      expect(result.uploadId, 'ticket-1');
    },
  );

  testWidgets('UploadField uses the app-provided UploadService', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final provided = UploadService();
    final injected = UploadService();

    await tester.pumpWidget(
      Provider<UploadService>.value(
        value: provided,
        child: const MaterialApp(
          home: Scaffold(
            body: Center(
              child: UploadField(
                purpose: UploadPurpose.profilePicture,
                variant: UploadFieldVariant.profilePicture,
              ),
            ),
          ),
        ),
      ),
    );

    final context = tester.element(find.byType(UploadField));
    expect(UploadField.resolveUploadService(context, null), same(provided));
    expect(UploadField.resolveUploadService(context, injected), same(injected));
  });

  test('license document upload sends the LICENSE_DOCUMENT purpose', () async {
    http.Request? presignRequest;
    final presignClient = MockClient((request) async {
      presignRequest = request;
      return http.Response(
        jsonEncode({
          'uploadId': 'license-ticket',
          'uploadUrl': 'https://storage.test/upload',
          'method': 'PUT',
          'headers': <String, String>{},
          'fields': null,
          'fileUrl': 'https://storage.test/license.pdf',
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final storageClient = MockClient((_) async => http.Response('', 200));
    final service = UploadService(
      apiClient: ApiClient(
        baseUrl: 'https://backend.test',
        client: presignClient,
        tokenGetter: () => 'signed-token',
      ),
      httpClient: storageClient,
    );

    final result = await service.uploadFile(
      purpose: UploadPurpose.licenseDocument,
      fileName: 'license.pdf',
      bytes: Uint8List.fromList([1, 2, 3, 4]),
    );

    expect(presignRequest, isNotNull);
    expect(presignRequest!.body, contains('LICENSE_DOCUMENT'));
    expect(presignRequest!.headers['Authorization'], 'Bearer signed-token');
    expect(result.uploadId, 'license-ticket');
    expect(result.contentType, 'application/pdf');
  });

  test('license document validation enforces type and size locally', () {
    final service = UploadService();

    expect(
      () => service.validateFileLocally(
        fileName: 'license.gif',
        fileSize: 100,
        purpose: UploadPurpose.licenseDocument,
      ),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          contains('License document must be a PDF, JPEG, or PNG'),
        ),
      ),
    );

    expect(
      () => service.validateFileLocally(
        fileName: 'license.pdf',
        fileSize: 6 * 1024 * 1024,
        purpose: UploadPurpose.licenseDocument,
      ),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          contains('License document must not exceed 5 MB'),
        ),
      ),
    );
  });

  test('Driver parses license document fields from the API', () {
    final driver = Driver.fromJson({
      'id': 7,
      'fullName': 'Happy Hogan',
      'verificationStatus': 'PENDING',
      'licenseDocumentUrl': 'https://storage.test/license.pdf',
      'licenseDocumentFileName': 'license.pdf',
      'licenseDocumentContentType': 'application/pdf',
    });

    expect(driver.licenseDocumentUrl, 'https://storage.test/license.pdf');
    expect(driver.licenseDocumentFileName, 'license.pdf');
    expect(driver.licenseDocumentContentType, 'application/pdf');
  });
}
