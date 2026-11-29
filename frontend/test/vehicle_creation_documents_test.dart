import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/presign_response.dart';
import 'package:frontend/models/vehicle.dart';
import 'package:frontend/models/vehicle_document.dart';
import 'package:frontend/providers/vehicle_provider.dart';
import 'package:frontend/screens/vehicle_form_screen.dart';
import 'package:frontend/services/document_api_service.dart';
import 'package:frontend/services/upload_service.dart';
import 'package:frontend/services/vehicle_api_service.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

base class _TestPickedFile extends PlatformFile {
  _TestPickedFile({required this.name, required this.bytes})
    : uri = Uri.file('/picked/$name');

  @override
  final String name;

  @override
  final Uri uri;

  final Uint8List bytes;

  @override
  XFile get xFile => XFile.fromData(bytes, name: name);

  @override
  int? lengthSync() => bytes.length;

  @override
  Future<int?> length() async => bytes.length;

  @override
  Future<Uint8List> readAsBytes() async => bytes;

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(bytes);
}

class _FakeFilePickerPlatform extends FilePickerPlatform {
  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    return [
      _TestPickedFile(
        name: 'registration.pdf',
        bytes: Uint8List.fromList([1, 2, 3, 4]),
      ),
    ];
  }
}

class _FakeUploadService extends UploadService {
  final List<String> purposes = <String>[];

  @override
  Future<UploadedFileResult> uploadFile({
    required String purpose,
    required String fileName,
    required Uint8List bytes,
  }) async {
    purposes.add(purpose);
    return UploadedFileResult(
      uploadId: 'document-ticket',
      fileName: fileName,
      fileSize: bytes.length,
      contentType: 'application/pdf',
      fileUrl: 'https://storage.test/registration.pdf',
    );
  }
}

class _FakeVehicleApiService extends VehicleApiService {
  _FakeVehicleApiService()
    : super(client: MockClient((_) async => http.Response('[]', 200)));

  @override
  Future<Vehicle> create(Map<String, dynamic> vehicleData) async {
    return Vehicle(
      id: 77,
      vehicleNumber: vehicleData['vehicleNumber'] as String,
      brand: vehicleData['brand'] as String,
      model: vehicleData['model'] as String,
      company: vehicleData['company'] as String? ?? '',
      vehicleType: vehicleData['vehicleType'] as String? ?? 'CAR',
      status: vehicleData['status'] as String? ?? 'ACTIVE',
    );
  }

  @override
  Future<List<Vehicle>> getAll() async => [];
}

class _RecordingDocumentApiService extends DocumentApiService {
  final List<int> vehicleIds = <int>[];
  final List<Map<String, dynamic>> payloads = <Map<String, dynamic>>[];

  _RecordingDocumentApiService()
    : super(client: MockClient((_) async => http.Response('{}', 201)));

  @override
  Future<VehicleDocument> create(
    int vehicleId,
    Map<String, dynamic> data,
  ) async {
    vehicleIds.add(vehicleId);
    payloads.add(data);
    return VehicleDocument(
      id: 1,
      vehicleId: vehicleId,
      vehicleNumber: 'DHAKA-GA-11-9988',
      documentType: data['documentType'] as String,
      expiryStatus: 'VALID',
      fileName: 'registration.pdf',
      fileSize: 4,
      contentType: 'application/pdf',
      fileUrl: 'https://storage.test/registration.pdf',
      uploadedByName: 'Admin',
    );
  }
}

void main() {
  testWidgets('new vehicle page uploads and saves a vehicle document', (
    tester,
  ) async {
    final previousPicker = FilePickerPlatform.instance;
    FilePickerPlatform.instance = _FakeFilePickerPlatform();
    addTearDown(() => FilePickerPlatform.instance = previousPicker);

    final uploadService = _FakeUploadService();
    final documentApi = _RecordingDocumentApiService();
    final router = GoRouter(
      initialLocation: '/vehicles/new',
      routes: [
        GoRoute(
          path: '/vehicles/new',
          builder: (context, state) => VehicleFormScreen(
            vehicleApiService: _FakeVehicleApiService(),
            documentApiService: documentApi,
            uploadService: uploadService,
          ),
        ),
        GoRoute(
          path: '/vehicles/:id',
          builder: (context, state) =>
              const Scaffold(body: Text('Vehicle detail')),
        ),
      ],
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) =>
                VehicleProvider(apiService: _FakeVehicleApiService()),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('vehicle-number-field')),
      'DHAKA-GA-11-9988',
    );
    await tester.enterText(
      find.byKey(const Key('vehicle-brand-field')),
      'Toyota',
    );
    await tester.enterText(
      find.byKey(const Key('vehicle-model-field')),
      'Hiace',
    );
    await tester.enterText(
      find.byKey(const Key('vehicle-company-field')),
      'Stark Transit',
    );

    final uploadPicker = find.text('Choose a file to upload');
    await tester.ensureVisible(uploadPicker);
    await tester.tap(uploadPicker);
    await tester.pumpAndSettle();

    final expiryField = tester.widget<TextField>(
      find.byKey(const Key('vehicle-document-expiry-date-0')),
    );
    expiryField.controller!.text = '2027-12-31';

    final submit = find.byKey(const Key('vehicle-form-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(uploadService.purposes, [UploadPurpose.vehicleDocument]);
    expect(documentApi.vehicleIds, [77]);
    expect(documentApi.payloads, [
      <String, dynamic>{
        'uploadId': 'document-ticket',
        'documentType': 'REGISTRATION',
        'expiryDate': '2027-12-31',
      },
    ]);
    expect(find.text('Vehicle detail'), findsOneWidget);
  });
}
