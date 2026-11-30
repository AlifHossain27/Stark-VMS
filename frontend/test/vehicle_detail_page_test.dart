import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_alerts_provider.dart';
import 'package:frontend/models/driver_summary.dart';
import 'package:frontend/models/maintenance_record.dart';
import 'package:frontend/models/page_response.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/models/vehicle.dart';
import 'package:frontend/models/vehicle_document.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/providers/vehicle_detail_provider.dart';
import 'package:frontend/services/document_api_service.dart';
import 'package:frontend/services/maintenance_api_service.dart';
import 'package:frontend/services/vehicle_api_service.dart';
import 'package:frontend/theme/app_theme.dart';
import 'package:frontend/widgets/app_avatar.dart';
import 'package:frontend/widgets/app_shell.dart';
import 'package:frontend/widgets/vehicle_detail_view.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeVehicleApiService extends VehicleApiService {
  _FakeVehicleApiService(this.vehicle);

  final Vehicle vehicle;

  @override
  Future<Vehicle> getById(int id) async => vehicle;
}

class _FakeDocumentApiService extends DocumentApiService {
  _FakeDocumentApiService(this.documents);

  final List<VehicleDocument> documents;

  @override
  Future<List<VehicleDocument>> getDocuments(int vehicleId) async => documents;
}

class _RecordingDocumentApiService extends DocumentApiService {
  _RecordingDocumentApiService(this.documents);

  final List<VehicleDocument> documents;
  final List<Map<String, dynamic>> updatePayloads = [];
  int? updatedDocumentId;

  @override
  Future<List<VehicleDocument>> getDocuments(int vehicleId) async => documents;

  @override
  Future<VehicleDocument> update(
    int vehicleId,
    int documentId,
    Map<String, dynamic> data,
  ) async {
    updatedDocumentId = documentId;
    updatePayloads.add(Map<String, dynamic>.from(data));
    return documents.firstWhere((document) => document.id == documentId);
  }
}

class _RecordingMaintenanceApiService extends MaintenanceApiService {
  _RecordingMaintenanceApiService(this.records, this.summary);

  final List<MaintenanceRecord> records;
  final MaintenanceSummary summary;
  final List<Map<String, dynamic>> createPayloads = [];
  final List<Map<String, dynamic>> updatePayloads = [];
  final List<int> deletedIds = [];

  @override
  Future<PageResponse<MaintenanceRecord>> getMaintenanceRecords(
    int vehicleId, {
    String? maintenanceType,
    String? from,
    String? to,
    int page = 0,
    int size = 10,
    String sort = 'serviceDate,desc',
  }) async {
    return PageResponse<MaintenanceRecord>(
      content: records,
      page: page,
      size: size,
      totalElements: records.length,
      totalPages: 1,
      first: true,
      last: true,
    );
  }

  @override
  Future<MaintenanceSummary> getSummary(int vehicleId) async => summary;

  @override
  Future<MaintenanceRecord> create(
    int vehicleId,
    Map<String, dynamic> data,
  ) async {
    createPayloads.add(Map<String, dynamic>.from(data));
    return records.first;
  }

  @override
  Future<MaintenanceRecord> update(
    int vehicleId,
    int id,
    Map<String, dynamic> data,
  ) async {
    updatePayloads.add(Map<String, dynamic>.from(data));
    return records.firstWhere((record) => record.id == id);
  }

  @override
  Future<void> delete(int vehicleId, int id) async {
    deletedIds.add(id);
  }
}

class _FakeMaintenanceApiService extends MaintenanceApiService {
  _FakeMaintenanceApiService(this.records, this.summary);

  final List<MaintenanceRecord> records;
  final MaintenanceSummary summary;

  @override
  Future<PageResponse<MaintenanceRecord>> getMaintenanceRecords(
    int vehicleId, {
    String? maintenanceType,
    String? from,
    String? to,
    int page = 0,
    int size = 10,
    String sort = 'serviceDate,desc',
  }) async {
    return PageResponse<MaintenanceRecord>(
      content: records,
      page: page,
      size: size,
      totalElements: records.length,
      totalPages: 1,
      first: true,
      last: true,
    );
  }

  @override
  Future<MaintenanceSummary> getSummary(int vehicleId) async => summary;
}

Vehicle _richVehicle() {
  return Vehicle(
    id: 12,
    vehicleNumber: 'DHAKA-GA-11-2233',
    brand: 'Toyota',
    model: 'Hiace',
    company: 'Stark Logistics',
    vehicleType: 'VAN',
    status: 'ACTIVE',
    driver: DriverSummary(
      id: 7,
      fullName: 'Rahim Uddin',
      phone: '+8801700000000',
      email: 'rahim@example.com',
      licenseExpiryDate: DateTime(2027, 5, 20),
      licenseExpiryStatus: 'VALID',
      verificationStatus: 'VERIFIED',
      licenseNumber: 'DL-12345',
      dateOfBirth: DateTime(1990, 1, 1),
      address: 'Dhaka, Bangladesh',
    ),
    expiredDocumentCount: 1,
    expiringSoonDocumentCount: 2,
    createdAt: DateTime.utc(2026, 11, 1, 10, 30),
    updatedAt: DateTime.utc(2026, 11, 20, 9, 15),
  );
}

Vehicle _redactedVehicle() {
  return Vehicle(
    id: 12,
    vehicleNumber: 'DHAKA-GA-11-2233',
    brand: 'Toyota',
    model: 'Hiace',
    company: 'Stark Logistics',
    vehicleType: 'VAN',
    status: 'ACTIVE',
    driver: const DriverSummary(
      id: 7,
      fullName: 'Rahim Uddin',
      phone: '+8801700000000',
    ),
  );
}

VehicleDetailProvider _provider({
  required Vehicle vehicle,
  List<VehicleDocument> documents = const [],
  DocumentApiService? documentService,
  List<MaintenanceRecord> records = const [],
  MaintenanceSummary summary = const MaintenanceSummary(
    recordCount: 0,
    totalCost: 0,
  ),
}) {
  return VehicleDetailProvider(
    vehicleService: _FakeVehicleApiService(vehicle),
    documentService: documentService ?? _FakeDocumentApiService(documents),
    maintenanceService: _FakeMaintenanceApiService(records, summary),
  );
}

Widget _createApp({
  required VehicleDetailProvider provider,
  required String role,
  bool allowMaintenanceWrite = false,
}) {
  final auth = AuthProvider();
  auth.setSessionForTest(
    token: 'test-token',
    user: User(
      id: 1,
      fullName: 'Tony Stark',
      email: 'tony@stark.com',
      role: role,
    ),
  );

  final router = GoRouter(
    initialLocation: '/vehicles/12',
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(currentLocation: '/vehicles/12', child: child),
        routes: [
          GoRoute(
            path: '/vehicles/:id',
            builder: (context, state) =>
                ChangeNotifierProvider<VehicleDetailProvider>.value(
                  value: provider,
                  child: VehicleDetailView(
                    vehicleId: 12,
                    allowMaintenanceWrite: allowMaintenanceWrite,
                  ),
                ),
          ),
        ],
      ),
    ],
  );

  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider.value(value: fakeAlertsProvider()),
    ],
    child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('vehicle detail page shows the full record', (tester) async {
    final provider = _provider(
      vehicle: _richVehicle(),
      documents: const [
        VehicleDocument(
          id: 11,
          vehicleId: 12,
          vehicleNumber: 'DHAKA-GA-11-2233',
          documentType: 'INSURANCE',
          documentNumber: 'INS-2026-0001',
          issueDate: '2026-01-01',
          expiryDate: '2026-12-31',
          expiryStatus: 'EXPIRED',
          notes: 'Renewal pending',
          fileName: 'insurance.pdf',
          fileSize: 204800,
          contentType: 'application/pdf',
          fileUrl: 'https://example.com/insurance.pdf',
          uploadedByName: 'Tony Stark',
        ),
      ],
      records: const [
        MaintenanceRecord(
          id: 21,
          vehicleId: 12,
          vehicleNumber: 'DHAKA-GA-11-2233',
          serviceDate: '2026-10-01',
          maintenanceType: 'ROUTINE_SERVICE',
          cost: 15000,
          workshop: 'Stark Motors',
          notes: 'Routine check',
        ),
      ],
      summary: const MaintenanceSummary(
        recordCount: 1,
        totalCost: 15000,
        lastServiceDate: '2026-10-01',
      ),
    );

    await tester.pumpWidget(_createApp(provider: provider, role: 'ADMIN'));
    await tester.pumpAndSettle();

    final header = find.byKey(const Key('vehicle-detail-header'));
    expect(header, findsOneWidget);
    expect(
      find.descendant(of: header, matching: find.text('Rahim Uddin')),
      findsNothing,
    );
    expect(
      find.descendant(of: header, matching: find.text('+8801700000000')),
      findsNothing,
    );
    expect(
      find.descendant(of: header, matching: find.byType(AppAvatar)),
      findsNothing,
    );
    expect(find.text('DHAKA-GA-11-2233'), findsWidgets);
    expect(find.text('Stark Logistics'), findsWidgets);
    expect(find.text('VEHICLE ID'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('1 expired document(s)'), findsOneWidget);
    expect(find.text('Rahim Uddin'), findsWidgets);
    expect(find.text('rahim@example.com'), findsOneWidget);
    expect(find.text('DL-12345'), findsOneWidget);
    expect(find.text('Dhaka, Bangladesh'), findsOneWidget);
    expect(find.text('VALID'), findsWidgets);
    expect(find.text('VERIFIED'), findsWidgets);
    expect(find.text('CREATED'), findsOneWidget);
    expect(find.text('LAST UPDATED'), findsOneWidget);

    await tester.tap(find.text('Documents'));
    await tester.pumpAndSettle();
    expect(find.text('INS-2026-0001'), findsOneWidget);
    expect(find.text('Issued: 2026-01-01'), findsOneWidget);
    expect(find.text('Notes: Renewal pending'), findsOneWidget);
    expect(find.text('Uploaded by Tony Stark'), findsOneWidget);

    await tester.tap(find.text('Maintenance'));
    await tester.pumpAndSettle();
    expect(find.text('Stark Motors'), findsOneWidget);
    expect(find.textContaining('15000.00'), findsWidgets);
  });

  testWidgets('redacted driver fields stay hidden for USER', (tester) async {
    final provider = _provider(vehicle: _redactedVehicle());

    await tester.pumpWidget(_createApp(provider: provider, role: 'USER'));
    await tester.pumpAndSettle();

    expect(find.text('Rahim Uddin'), findsWidgets);
    expect(find.text('rahim@example.com'), findsNothing);
    expect(find.text('DL-12345'), findsNothing);
    expect(find.text('Dhaka, Bangladesh'), findsNothing);
    expect(find.text('VERIFIED'), findsNothing);
    expect(
      find.byKey(const Key('app-shell-register-vehicle-button')),
      findsNothing,
    );
    expect(find.byKey(const Key('vehicle-detail-edit-button')), findsNothing);
  });

  testWidgets('USER vehicle detail keeps documents and maintenance locked', (
    tester,
  ) async {
    const document = VehicleDocument(
      id: 11,
      vehicleId: 12,
      vehicleNumber: 'DHAKA-GA-11-2233',
      documentType: 'INSURANCE',
      documentNumber: 'INS-2026-0001',
      expiryDate: '2026-12-31',
      expiryStatus: 'VALID',
      fileName: 'insurance.pdf',
      fileSize: 204800,
      contentType: 'application/pdf',
      fileUrl: 'https://example.com/insurance.pdf',
      uploadedByName: 'Tony Stark',
    );
    const record = MaintenanceRecord(
      id: 21,
      vehicleId: 12,
      vehicleNumber: 'DHAKA-GA-11-2233',
      serviceDate: '2026-10-01',
      maintenanceType: 'ROUTINE_SERVICE',
      cost: 15000,
      workshop: 'Stark Motors',
    );
    final provider = _provider(
      vehicle: _redactedVehicle(),
      documents: const [document],
      records: const [record],
    );

    await tester.pumpWidget(_createApp(provider: provider, role: 'USER'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('vehicle-detail-tabs-locked-notice')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.lock_outline), findsNWidgets(2));
    expect(provider.documents, isEmpty);
    expect(provider.maintenanceRecords, isEmpty);
    expect(
      find.byKey(const Key('vehicle-detail-driver-profile-button')),
      findsNothing,
    );

    await tester.tap(find.text('Documents'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('VEHICLE ID'), findsOneWidget);
    expect(find.text('INS-2026-0001'), findsNothing);

    await tester.tap(find.text('Maintenance'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('VEHICLE ID'), findsOneWidget);
    expect(find.text('Stark Motors'), findsNothing);
  });

  testWidgets('assigned driver can add and edit maintenance records', (
    tester,
  ) async {
    const record = MaintenanceRecord(
      id: 21,
      vehicleId: 12,
      vehicleNumber: 'DHAKA-GA-11-2233',
      serviceDate: '2026-10-01',
      maintenanceType: 'OIL_CHANGE',
      cost: 15000,
      workshop: 'Stark Motors',
    );
    final maintenanceService = _RecordingMaintenanceApiService(
      const [record],
      const MaintenanceSummary(
        recordCount: 1,
        totalCost: 15000,
        lastServiceDate: '2026-10-01',
      ),
    );
    final provider = VehicleDetailProvider(
      vehicleService: _FakeVehicleApiService(_richVehicle()),
      documentService: _FakeDocumentApiService(const []),
      maintenanceService: maintenanceService,
    );

    await tester.pumpWidget(
      _createApp(
        provider: provider,
        role: 'DRIVER',
        allowMaintenanceWrite: true,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maintenance'));
    await tester.pumpAndSettle();

    expect(find.text('Log Service'), findsOneWidget);
    expect(find.byTooltip('Edit record'), findsOneWidget);
    expect(find.byTooltip('Delete record'), findsNothing);

    await tester.ensureVisible(find.text('Log Service'));
    await tester.tap(find.text('Log Service'));
    await tester.pumpAndSettle();

    final costField = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.hintText == '0.00',
    );
    final workshopField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'e.g. Navana Toyota Service Center',
    );
    await tester.ensureVisible(costField);
    await tester.enterText(costField, '2500.00');
    await tester.ensureVisible(workshopField);
    await tester.enterText(workshopField, 'Happy Garage');
    await tester.ensureVisible(find.text('Log Service Record'));
    await tester.tap(find.text('Log Service Record'));
    await tester.pumpAndSettle();

    expect(maintenanceService.createPayloads, hasLength(1));
    expect(maintenanceService.createPayloads.first['cost'], 2500.0);
    expect(maintenanceService.createPayloads.first['workshop'], 'Happy Garage');

    await tester.ensureVisible(find.byTooltip('Edit record'));
    await tester.tap(find.byTooltip('Edit record'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(workshopField);
    await tester.enterText(workshopField, 'Updated Garage');
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(maintenanceService.updatePayloads, hasLength(1));
    expect(
      maintenanceService.updatePayloads.first['workshop'],
      'Updated Garage',
    );
    expect(maintenanceService.deletedIds, isEmpty);
  });

  testWidgets(
    'editing a document sends the contract fields and closes the panel',
    (tester) async {
      const document = VehicleDocument(
        id: 11,
        vehicleId: 12,
        vehicleNumber: 'DHAKA-GA-11-2233',
        documentType: 'INSURANCE',
        documentNumber: 'INS-2026-0001',
        issueDate: '2026-01-01',
        expiryDate: '2026-12-31',
        expiryStatus: 'VALID',
        notes: 'Renewal pending',
        fileName: 'insurance.pdf',
        fileSize: 204800,
        contentType: 'application/pdf',
        fileUrl: 'https://example.com/insurance.pdf',
        uploadedByName: 'Tony Stark',
      );
      final documentService = _RecordingDocumentApiService([document]);
      final provider = _provider(
        vehicle: _richVehicle(),
        documents: const [document],
        documentService: documentService,
      );

      await tester.pumpWidget(_createApp(provider: provider, role: 'ADMIN'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Documents'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('vehicle-document-edit-11')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('vehicle-document-edit-11')));
      await tester.pumpAndSettle();

      expect(find.text('Edit Document'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const Key('document-number-field')),
            )
            .controller!
            .text,
        'INS-2026-0001',
      );

      await tester.enterText(
        find.byKey(const Key('document-number-field')),
        'INS-2026-9999',
      );
      await tester.enterText(
        find.byKey(const Key('document-notes-field')),
        'Updated notes',
      );
      await tester.ensureVisible(find.byKey(const Key('document-save-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('document-save-button')));
      await tester.pumpAndSettle();

      expect(documentService.updatedDocumentId, 11);
      expect(documentService.updatePayloads, hasLength(1));
      final payload = documentService.updatePayloads.single;
      expect(payload['documentType'], 'INSURANCE');
      expect(payload['documentNumber'], 'INS-2026-9999');
      expect(payload['issueDate'], '2026-01-01');
      expect(payload['expiryDate'], '2026-12-31');
      expect(payload['notes'], 'Updated notes');
      expect(payload.containsKey('name'), isFalse);
      expect(payload.containsKey('uploadId'), isFalse);
      expect(find.text('Edit Document'), findsNothing);
    },
  );

  testWidgets('vehicle detail uses the shell scrollbar', (tester) async {
    tester.view.physicalSize = const Size(1920, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final provider = _provider(vehicle: _richVehicle());
    await tester.pumpWidget(_createApp(provider: provider, role: 'ADMIN'));
    await tester.pumpAndSettle();

    final scrollable = find.byKey(const Key('vehicle-detail-scroll-view'));
    expect(scrollable, findsOneWidget);

    final controller = ShellScrollController.maybeOf(
      tester.element(scrollable),
    );
    expect(controller, isNotNull);
    expect(controller!.hasClients, isTrue);
    expect(controller.position.maxScrollExtent, greaterThan(0));

    final scrollbar = find.byKey(const Key('app-shell-scrollbar'));
    expect(scrollbar, findsOneWidget);
    expect(tester.getRect(scrollbar).right, 1920.0);

    await tester.sendEventToBinding(
      const PointerScrollEvent(
        position: Offset(300, 400),
        scrollDelta: Offset(0, 240),
      ),
    );
    await tester.pumpAndSettle();

    expect(controller.offset, 240.0);
  });
}
