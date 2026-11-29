import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/maintenance_record.dart';
import '../models/page_response.dart';
import '../models/vehicle.dart';
import '../models/vehicle_document.dart';
import '../providers/auth_provider.dart';
import '../services/api_exception.dart';
import '../services/document_api_service.dart';
import '../services/maintenance_api_service.dart';
import '../services/vehicle_api_service.dart';

class VehicleDetailProvider extends ChangeNotifier {
  final VehicleApiService _vehicleService;
  final DocumentApiService _documentService;
  final MaintenanceApiService _maintenanceService;

  Vehicle? _vehicle;
  List<VehicleDocument> _documents = [];
  PageResponse<MaintenanceRecord> _maintenancePage = PageResponse.empty();
  MaintenanceSummary? _maintenanceSummary;

  bool _isLoadingVehicle = false;
  bool _isLoadingDocuments = false;
  bool _isLoadingMaintenance = false;
  bool _isActionRunning = false;

  String? _vehicleError;
  String? _documentError;
  String? _maintenanceError;
  String? _actionError;
  Map<String, String> _fieldErrors = const {};

  // Maintenance query state
  String? _maintenanceType;
  String? _fromDate;
  String? _toDate;
  int _maintenancePageNum = 0;
  int _maintenancePageSize = 10;
  String _maintenanceSort = 'serviceDate,desc';

  VehicleDetailProvider({
    VehicleApiService? vehicleService,
    DocumentApiService? documentService,
    MaintenanceApiService? maintenanceService,
    AuthProvider? authProvider,
    http.Client? httpClient,
  }) : _vehicleService =
           vehicleService ??
           VehicleApiService(
             client: httpClient,
             tokenGetter: authProvider == null
                 ? null
                 : () => authProvider.token,
             onUnauthorized: authProvider == null
                 ? null
                 : () => authProvider.handleSessionExpired(),
             onSlowStateChanged: authProvider == null
                 ? null
                 : (slow) => authProvider.setServerWakingUp(slow),
           ),
       _documentService =
           documentService ??
           DocumentApiService(
             client: httpClient,
             tokenGetter: authProvider == null
                 ? null
                 : () => authProvider.token,
             onUnauthorized: authProvider == null
                 ? null
                 : () => authProvider.handleSessionExpired(),
             onSlowStateChanged: authProvider == null
                 ? null
                 : (slow) => authProvider.setServerWakingUp(slow),
           ),
       _maintenanceService =
           maintenanceService ??
           MaintenanceApiService(
             client: httpClient,
             tokenGetter: authProvider == null
                 ? null
                 : () => authProvider.token,
             onUnauthorized: authProvider == null
                 ? null
                 : () => authProvider.handleSessionExpired(),
             onSlowStateChanged: authProvider == null
                 ? null
                 : (slow) => authProvider.setServerWakingUp(slow),
           );

  Vehicle? get vehicle => _vehicle;
  List<VehicleDocument> get documents => _documents;
  PageResponse<MaintenanceRecord> get maintenancePage => _maintenancePage;
  List<MaintenanceRecord> get maintenanceRecords => _maintenancePage.content;
  MaintenanceSummary? get maintenanceSummary => _maintenanceSummary;

  bool get isLoadingVehicle => _isLoadingVehicle;
  bool get isLoadingDocuments => _isLoadingDocuments;
  bool get isLoadingMaintenance => _isLoadingMaintenance;
  bool get isActionRunning => _isActionRunning;

  String? get vehicleError => _vehicleError;
  String? get documentError => _documentError;
  String? get maintenanceError => _maintenanceError;
  String? get actionError => _actionError;
  Map<String, String> get fieldErrors => _fieldErrors;

  String? get maintenanceType => _maintenanceType;
  String? get fromDate => _fromDate;
  String? get toDate => _toDate;
  int get maintenancePageNum => _maintenancePageNum;
  int get maintenancePageSize => _maintenancePageSize;
  String get maintenanceSort => _maintenanceSort;

  void clearErrors() {
    _actionError = null;
    _fieldErrors = const {};
    notifyListeners();
  }

  /// Initial full load for a vehicle ID
  Future<void> loadAll(int vehicleId) async {
    await Future.wait([
      loadVehicle(vehicleId),
      loadDocuments(vehicleId),
      loadMaintenance(vehicleId),
      loadMaintenanceSummary(vehicleId),
    ]);
  }

  Future<void> loadVehicle(int vehicleId) async {
    _isLoadingVehicle = true;
    _vehicleError = null;
    notifyListeners();

    try {
      _vehicle = await _vehicleService.getById(vehicleId);
      _isLoadingVehicle = false;
      notifyListeners();
    } on ApiException catch (e) {
      _isLoadingVehicle = false;
      _vehicleError = e.userFriendlyMessage;
      notifyListeners();
    } catch (e) {
      _isLoadingVehicle = false;
      _vehicleError = 'Failed to load vehicle details: $e';
      notifyListeners();
    }
  }

  Future<void> loadDocuments(int vehicleId) async {
    _isLoadingDocuments = true;
    _documentError = null;
    notifyListeners();

    try {
      _documents = await _documentService.getDocuments(vehicleId);
      _isLoadingDocuments = false;
      notifyListeners();
    } on ApiException catch (e) {
      _isLoadingDocuments = false;
      _documentError = e.userFriendlyMessage;
      notifyListeners();
    } catch (e) {
      _isLoadingDocuments = false;
      _documentError = 'Failed to load documents: $e';
      notifyListeners();
    }
  }

  Future<void> loadMaintenance(int vehicleId) async {
    _isLoadingMaintenance = true;
    _maintenanceError = null;
    notifyListeners();

    try {
      _maintenancePage = await _maintenanceService.getMaintenanceRecords(
        vehicleId,
        maintenanceType: _maintenanceType,
        from: _fromDate,
        to: _toDate,
        page: _maintenancePageNum,
        size: _maintenancePageSize,
        sort: _maintenanceSort,
      );
      _isLoadingMaintenance = false;
      notifyListeners();
    } on ApiException catch (e) {
      _isLoadingMaintenance = false;
      _maintenanceError = e.userFriendlyMessage;
      notifyListeners();
    } catch (e) {
      _isLoadingMaintenance = false;
      _maintenanceError = 'Failed to load maintenance records: $e';
      notifyListeners();
    }
  }

  Future<void> loadMaintenanceSummary(int vehicleId) async {
    try {
      _maintenanceSummary = await _maintenanceService.getSummary(vehicleId);
      notifyListeners();
    } catch (_) {
      // Summary error is non-fatal
    }
  }

  void setMaintenanceFilter({String? type, String? from, String? to}) {
    _maintenanceType = type;
    _fromDate = from;
    _toDate = to;
    _maintenancePageNum = 0;
    if (_vehicle != null) {
      loadMaintenance(_vehicle!.id);
    }
  }

  void setMaintenancePage(int page) {
    if (_maintenancePageNum == page) return;
    _maintenancePageNum = page;
    if (_vehicle != null) {
      loadMaintenance(_vehicle!.id);
    }
  }

  void setMaintenancePageSize(int size) {
    if (_maintenancePageSize == size) return;
    _maintenancePageSize = size;
    _maintenancePageNum = 0;
    if (_vehicle != null) {
      loadMaintenance(_vehicle!.id);
    }
  }

  void setMaintenanceSort(String sort) {
    if (_maintenanceSort == sort) return;
    _maintenanceSort = sort;
    _maintenancePageNum = 0;
    if (_vehicle != null) {
      loadMaintenance(_vehicle!.id);
    }
  }

  // Document CRUD
  Map<String, dynamic> _documentPayload({
    required String documentType,
    String? documentNumber,
    String? issueDate,
    String? expiryDate,
    String? notes,
    String? uploadId,
  }) {
    String? cleaned(String? value) {
      final trimmed = value?.trim() ?? '';
      return trimmed.isEmpty ? null : trimmed;
    }

    final number = cleaned(documentNumber);
    final issue = cleaned(issueDate);
    final expiry = cleaned(expiryDate);
    final documentNotes = cleaned(notes);
    final upload = cleaned(uploadId);

    return <String, dynamic>{
      'documentType': documentType,
      'documentNumber': ?number,
      'issueDate': ?issue,
      'expiryDate': ?expiry,
      'notes': ?documentNotes,
      'uploadId': ?upload,
    };
  }

  Future<bool> addDocument({
    required int vehicleId,
    required String documentType,
    String? documentNumber,
    String? issueDate,
    String? expiryDate,
    String? notes,
    required String uploadId,
  }) async {
    _isActionRunning = true;
    _actionError = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final data = _documentPayload(
        documentType: documentType,
        documentNumber: documentNumber,
        issueDate: issueDate,
        expiryDate: expiryDate,
        notes: notes,
        uploadId: uploadId,
      );
      await _documentService.create(vehicleId, data);
      await loadDocuments(vehicleId);
      await loadVehicle(vehicleId); // Refresh document counts on vehicle
      _isActionRunning = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _isActionRunning = false;
      _actionError = e.userFriendlyMessage;
      _fieldErrors = e.fieldErrors;
      notifyListeners();
      return false;
    } catch (e) {
      _isActionRunning = false;
      _actionError = 'Failed to add document';
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateDocument({
    required int vehicleId,
    required int documentId,
    required String documentType,
    String? documentNumber,
    String? issueDate,
    String? expiryDate,
    String? notes,
    String? uploadId,
  }) async {
    _isActionRunning = true;
    _actionError = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final data = _documentPayload(
        documentType: documentType,
        documentNumber: documentNumber,
        issueDate: issueDate,
        expiryDate: expiryDate,
        notes: notes,
        uploadId: uploadId,
      );
      await _documentService.update(vehicleId, documentId, data);
      await loadDocuments(vehicleId);
      await loadVehicle(vehicleId);
      _isActionRunning = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _isActionRunning = false;
      _actionError = e.userFriendlyMessage;
      _fieldErrors = e.fieldErrors;
      notifyListeners();
      return false;
    } catch (e) {
      _isActionRunning = false;
      _actionError = 'Failed to update document';
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteDocument(int vehicleId, int documentId) async {
    _isActionRunning = true;
    _actionError = null;
    notifyListeners();

    try {
      await _documentService.delete(vehicleId, documentId);
      await loadDocuments(vehicleId);
      await loadVehicle(vehicleId);
      _isActionRunning = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _isActionRunning = false;
      _actionError = e.userFriendlyMessage;
      notifyListeners();
      return false;
    } catch (e) {
      _isActionRunning = false;
      _actionError = 'Failed to delete document: $e';
      notifyListeners();
      return false;
    }
  }

  // Maintenance CRUD
  Future<bool> addMaintenance({
    required int vehicleId,
    required String maintenanceType,
    required String serviceDate,
    required double cost,
    required String workshop,
    String? notes,
  }) async {
    _isActionRunning = true;
    _actionError = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final data = <String, dynamic>{
        'maintenanceType': maintenanceType,
        'serviceDate': serviceDate.trim(),
        'cost': cost,
        'workshop': workshop.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      };
      await _maintenanceService.create(vehicleId, data);
      await loadMaintenance(vehicleId);
      await loadMaintenanceSummary(vehicleId);
      _isActionRunning = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _isActionRunning = false;
      _actionError = e.userFriendlyMessage;
      _fieldErrors = e.fieldErrors;
      notifyListeners();
      return false;
    } catch (e) {
      _isActionRunning = false;
      _actionError = 'Failed to create maintenance record: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateMaintenance({
    required int vehicleId,
    required int recordId,
    required String maintenanceType,
    required String serviceDate,
    required double cost,
    required String workshop,
    String? notes,
  }) async {
    _isActionRunning = true;
    _actionError = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final data = <String, dynamic>{
        'maintenanceType': maintenanceType,
        'serviceDate': serviceDate.trim(),
        'cost': cost,
        'workshop': workshop.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      };
      await _maintenanceService.update(vehicleId, recordId, data);
      await loadMaintenance(vehicleId);
      await loadMaintenanceSummary(vehicleId);
      _isActionRunning = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _isActionRunning = false;
      _actionError = e.userFriendlyMessage;
      _fieldErrors = e.fieldErrors;
      notifyListeners();
      return false;
    } catch (e) {
      _isActionRunning = false;
      _actionError = 'Failed to update maintenance record: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteMaintenance(int vehicleId, int recordId) async {
    _isActionRunning = true;
    _actionError = null;
    notifyListeners();

    try {
      await _maintenanceService.delete(vehicleId, recordId);
      await loadMaintenance(vehicleId);
      await loadMaintenanceSummary(vehicleId);
      _isActionRunning = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _isActionRunning = false;
      _actionError = e.userFriendlyMessage;
      notifyListeners();
      return false;
    } catch (e) {
      _isActionRunning = false;
      _actionError = 'Failed to delete maintenance record: $e';
      notifyListeners();
      return false;
    }
  }
}
