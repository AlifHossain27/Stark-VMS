import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/driver.dart';
import '../models/vehicle.dart';
import '../providers/auth_provider.dart';
import '../providers/vehicle_provider.dart';
import '../services/api_exception.dart';
import '../services/document_api_service.dart';
import '../services/driver_api_service.dart';
import '../services/upload_service.dart';
import '../services/vehicle_api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';
import '../widgets/app_shell.dart';
import '../widgets/app_toast.dart';
import '../widgets/section_card.dart';
import '../widgets/skeletons.dart';
import '../widgets/vehicle_documents_field.dart';

class VehicleFormScreen extends StatefulWidget {
  final Vehicle? vehicle;
  final int? vehicleId;
  final VehicleApiService? vehicleApiService;
  final DriverApiService? driverApiService;
  final DocumentApiService? documentApiService;
  final UploadService? uploadService;

  const VehicleFormScreen({
    super.key,
    this.vehicle,
    this.vehicleId,
    this.vehicleApiService,
    this.driverApiService,
    this.documentApiService,
    this.uploadService,
  });

  @override
  State<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends State<VehicleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _documentsKey = GlobalKey<VehicleDocumentsFieldState>();

  final _vehicleNumberController = TextEditingController();
  final _brandController = TextEditingController();
  final _modelController = TextEditingController();
  final _companyController = TextEditingController();

  String _selectedVehicleType = 'CAR';
  String _selectedStatus = 'ACTIVE';
  int? _selectedDriverId;

  List<DriverOption> _verifiedDrivers = [];
  bool _isLoadingDrivers = false;
  String? _driverLoadError;
  bool _isLoadingVehicle = false;
  bool _isSubmitting = false;

  String? _errorMessage;
  Map<String, String> _serverFieldErrors = {};

  static const List<String> _vehicleTypes = [
    'CAR',
    'VAN',
    'TRUCK',
    'BUS',
    'MOTORCYCLE',
    'OTHER',
  ];

  static const List<String> _statusValues = [
    'ACTIVE',
    'INACTIVE',
    'MAINTENANCE',
  ];

  static const Set<String> _assignmentErrorCodes = {
    'DRIVER_NOT_VERIFIED',
    'DRIVER_LICENSE_EXPIRED',
    'DRIVER_ALREADY_ASSIGNED',
    'VEHICLE_INACTIVE',
  };

  bool get isEditMode => widget.vehicle != null || widget.vehicleId != null;
  int? get currentVehicleId => widget.vehicle?.id ?? widget.vehicleId;

  /// Documents are attached only from the dedicated create page. Editing a
  /// vehicle keeps its existing detail-screen document manager.
  bool get _showDocuments => !isEditMode;

  /// Keep the standalone form narrow enough to read, while using the shell's
  /// page width so the scrollbar can live at the viewport edge.
  double get _standaloneMaxWidth =>
      AppShell.maxContentWidth - AppSpacing.xxl * 4;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initData());
  }

  AuthProvider? get _authOrNull {
    try {
      return context.read<AuthProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  VehicleApiService get _vehicleApi {
    if (widget.vehicleApiService != null) return widget.vehicleApiService!;

    final auth = _authOrNull;
    if (auth == null) return VehicleApiService();

    return VehicleApiService(
      tokenGetter: () => auth.token,
      onUnauthorized: () => auth.handleSessionExpired(),
      onSlowStateChanged: (slow) => auth.setServerWakingUp(slow),
    );
  }

  DriverApiService get _driverApi {
    if (widget.driverApiService != null) return widget.driverApiService!;

    final auth = _authOrNull;
    if (auth == null) return DriverApiService();

    return DriverApiService(
      tokenGetter: () => auth.token,
      onUnauthorized: () => auth.handleSessionExpired(),
      onSlowStateChanged: (slow) => auth.setServerWakingUp(slow),
    );
  }

  DocumentApiService get _documentApi {
    if (widget.documentApiService != null) return widget.documentApiService!;

    final auth = _authOrNull;
    if (auth == null) return DocumentApiService();

    return DocumentApiService(
      tokenGetter: () => auth.token,
      onUnauthorized: () => auth.handleSessionExpired(),
      onSlowStateChanged: (slow) => auth.setServerWakingUp(slow),
    );
  }

  Future<void> _initData() async {
    // 1. If we have a vehicle passed in, populate
    if (widget.vehicle != null) {
      _populateFromVehicle(widget.vehicle!);
    } else if (widget.vehicleId != null) {
      // Load vehicle by ID
      setState(() => _isLoadingVehicle = true);
      try {
        final vehicle = await _vehicleApi.getById(widget.vehicleId!);
        if (mounted) {
          _populateFromVehicle(vehicle);
        }
      } catch (e) {
        if (mounted) {
          setState(() => _errorMessage = 'Failed to load vehicle details: $e');
        }
      } finally {
        if (mounted) {
          setState(() => _isLoadingVehicle = false);
        }
      }
    }

    // 2. Load verified drivers for dropdown
    await _loadVerifiedDrivers();
  }

  Future<void> _loadVerifiedDrivers() async {
    setState(() {
      _isLoadingDrivers = true;
      _driverLoadError = null;
    });

    try {
      final drivers = await _driverApi.getVerifiedDrivers();
      if (mounted) {
        setState(() => _verifiedDrivers = drivers);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _driverLoadError = e.userFriendlyMessage);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _driverLoadError =
              'Unable to load verified drivers. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingDrivers = false);
      }
    }
  }

  void _populateFromVehicle(Vehicle v) {
    _vehicleNumberController.text = v.vehicleNumber;
    _brandController.text = v.brand;
    _modelController.text = v.model;
    _companyController.text = v.company;

    final upperType = v.vehicleType.toUpperCase();
    _selectedVehicleType = _vehicleTypes.contains(upperType)
        ? upperType
        : 'OTHER';

    final upperStatus = v.status.toUpperCase();
    _selectedStatus = _statusValues.contains(upperStatus)
        ? upperStatus
        : 'ACTIVE';

    _selectedDriverId = v.driver?.id ?? v.driverId;
  }

  @override
  void dispose() {
    _vehicleNumberController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    _companyController.dispose();
    super.dispose();
  }

  void _close() {
    if (isEditMode && currentVehicleId != null) {
      context.go('/vehicles/$currentVehicleId');
    } else {
      context.go('/vehicles');
    }
  }

  void _finishSuccess(String message, {required String navigateTo}) {
    AppToast.success(
      context,
      message,
      title: isEditMode ? 'Vehicle updated' : 'Vehicle created',
    );
    context.go(navigateTo);
  }

  Future<void> _submitForm() async {
    setState(() {
      _serverFieldErrors = {};
      _errorMessage = null;
    });

    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (_showDocuments && !(_documentsKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isSubmitting = true);

    // If status is INACTIVE, contract says driver must not be sent / will be cleared
    final effectiveDriverId = _selectedStatus == 'INACTIVE'
        ? null
        : _selectedDriverId;

    final vehicleData = <String, dynamic>{
      'vehicleNumber': _vehicleNumberController.text.trim().toUpperCase(),
      'brand': _brandController.text.trim(),
      'model': _modelController.text.trim(),
      'company': _companyController.text.trim(),
      'vehicleType': _selectedVehicleType,
      'status': _selectedStatus,
      'driverId': effectiveDriverId,
    };

    final provider = context.read<VehicleProvider>();

    try {
      if (isEditMode) {
        await provider.updateVehicle(currentVehicleId!, vehicleData);
        if (mounted) {
          _finishSuccess(
            'Vehicle ${_vehicleNumberController.text.trim().toUpperCase()} updated successfully!',
            navigateTo: '/vehicles/$currentVehicleId',
          );
        }
      } else {
        final created = await provider.createVehicle(vehicleData);
        final List<VehicleDocumentDraft> drafts = _showDocuments
            ? (_documentsKey.currentState?.drafts ?? <VehicleDocumentDraft>[])
            : <VehicleDocumentDraft>[];
        final documentFailures = await _saveDocuments(created.id, drafts);
        if (mounted) {
          if (documentFailures.isEmpty) {
            _finishSuccess(
              'Vehicle ${created.vehicleNumber} created successfully!',
              navigateTo: '/vehicles/${created.id}',
            );
          } else {
            AppToast.error(
              context,
              'Vehicle created, but ${documentFailures.length} document(s) '
              'could not be saved. Add them from the vehicle page.',
              title: 'Vehicle created',
            );
            context.go('/vehicles/${created.id}');
          }
        }
      }
    } on ApiException catch (e) {
      if (mounted) {
        final fieldErrors = Map<String, String>.from(e.fieldErrors);
        if (_assignmentErrorCodes.contains(e.code) &&
            !fieldErrors.containsKey('driverId')) {
          fieldErrors['driverId'] = e.userFriendlyMessage;
        }
        setState(() {
          _errorMessage = e.userFriendlyMessage;
          _serverFieldErrors = fieldErrors;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'An error occurred: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  /// Saves already-uploaded documents one by one. Failures are returned so the
  /// vehicle is still usable and the user can add the missing files later.
  Future<List<String>> _saveDocuments(
    int vehicleId,
    List<VehicleDocumentDraft> drafts,
  ) async {
    final failures = <String>[];

    for (final draft in drafts) {
      try {
        await _documentApi.create(vehicleId, draft.toPayload());
      } on ApiException catch (e) {
        failures.add('${draft.fileName}: ${e.userFriendlyMessage}');
      } catch (_) {
        failures.add('${draft.fileName}: save failed');
      }
    }

    return failures;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingVehicle) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: SkeletonCard(height: 400)),
      );
    }

    final formView = Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            key: const Key('vehicle-form-scroll-view'),
            controller: ShellScrollController.maybeOf(context),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: _standaloneMaxWidth),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppEntrance(child: _buildStandaloneHeader()),
                      const SizedBox(height: AppSpacing.lg),
                      AppEntrance(index: 1, child: _buildJourneyStrip()),
                      const SizedBox(height: AppSpacing.xl),

                      // Error banner
                      if (_errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.dangerTint,
                            borderRadius: BorderRadius.circular(
                              AppRadius.input,
                            ),
                            border: Border.all(
                              color: AppColors.danger.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline,
                                color: AppColors.danger,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.danger,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],

                      // Vehicle Identification Section
                      AppEntrance(
                        index: 2,
                        child: SectionCard(
                          title: 'Vehicle Identification',
                          helperText: 'Official registration number, brand, model and company.',
                          icon: Icons.badge_outlined,
                          trailing: _buildStepChip('01'),
                          child: Column(
                            children: [
                              _buildTextField(
                                fieldKey: const Key('vehicle-number-field'),
                                controller: _vehicleNumberController,
                                label: 'Vehicle Number *',
                                hintText: 'e.g. DHA-11-2233',
                                textCapitalization:
                                    TextCapitalization.characters,
                                errorText: _serverFieldErrors['vehicleNumber'],
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return 'Vehicle number is required';
                                  }
                                  if (v.trim().length < 3 ||
                                      v.trim().length > 20) {
                                    return 'Must be between 3 and 20 characters';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              _buildResponsiveFieldPair(
                                first: _buildTextField(
                                  fieldKey: const Key('vehicle-brand-field'),
                                  controller: _brandController,
                                  label: 'Brand / Make *',
                                  hintText: 'e.g. Toyota',
                                  errorText: _serverFieldErrors['brand'],
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return 'Brand is required';
                                    }
                                    if (v.trim().length > 50) {
                                      return 'Must be 50 characters or fewer';
                                    }
                                    return null;
                                  },
                                ),
                                second: _buildTextField(
                                  fieldKey: const Key('vehicle-model-field'),
                                  controller: _modelController,
                                  label: 'Model *',
                                  hintText: 'e.g. Corolla Altis',
                                  errorText: _serverFieldErrors['model'],
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return 'Model is required';
                                    }
                                    if (v.trim().length > 50) {
                                      return 'Must be 50 characters or fewer';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              _buildResponsiveFieldPair(
                                first: _buildTextField(
                                  fieldKey: const Key('vehicle-company-field'),
                                  controller: _companyController,
                                  label: 'Company / Subsidiary *',
                                  hintText: 'e.g. Stark Industries',
                                  errorText: _serverFieldErrors['company'],
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return 'Company is required';
                                    }
                                    if (v.trim().length > 100) {
                                      return 'Must be 100 characters or fewer';
                                    }
                                    return null;
                                  },
                                ),
                                second: _buildDropdownField<String>(
                                  label: 'Vehicle Type *',
                                  value: _selectedVehicleType,
                                  items: _vehicleTypes.map((t) {
                                    return DropdownMenuItem(
                                      value: t,
                                      child: Text(
                                        t,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(
                                        () => _selectedVehicleType = val,
                                      );
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // Operational Status Section
                      AppEntrance(
                        index: 3,
                        child: SectionCard(
                          title: 'Operational Status',
                          helperText:
                              'Current fleet readiness state of the vehicle.',
                          icon: Icons.bolt_outlined,
                          trailing: _buildStepChip('02'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: AppSpacing.s12,
                                runSpacing: AppSpacing.s12,
                                children: _statusValues
                                    .map(_buildStatusChoice)
                                    .toList(),
                              ),
                              if (_selectedStatus == 'INACTIVE') ...[
                                const SizedBox(height: AppSpacing.md),
                                _buildInlineNotice(
                                  message: 'Setting a vehicle to INACTIVE automatically removes its assigned driver.',
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // Driver Assignment Section
                      AppEntrance(
                        index: 4,
                        child: SectionCard(
                          title: 'Driver Assignment',
                          helperText: 'Assign an onboarding-verified driver to this vehicle.',
                          icon: Icons.person_outline_rounded,
                          trailing: _buildStepChip('02'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (_selectedStatus == 'INACTIVE')
                                _buildInlineNotice(
                                  message: 'Driver assignment is disabled while the vehicle is INACTIVE.',
                                )
                              else
                                _buildDriverSelection(),
                            ],
                          ),
                        ),
                      ),
                      if (_showDocuments) ...[
                        const SizedBox(height: AppSpacing.xl),
                        AppEntrance(
                          index: 5,
                          child: SectionCard(
                            title: 'Vehicle Documents',
                            helperText:
                                'Registration, tax token, insurance, '
                                'fitness certificate or other files.',
                            icon: Icons.description_outlined,
                            trailing: _buildStepChip('03'),
                            child: VehicleDocumentsField(
                              key: _documentsKey,
                              uploadService: widget.uploadService,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(
                        height:
                            AppSpacing.xxl +
                            AppSpacing.lg +
                            AppSpacing.md +
                            AppSpacing.s12,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        _buildStandaloneFooter(),
      ],
    );

    return Scaffold(backgroundColor: AppColors.background, body: formView);
  }

  /// A compact editorial hero that frames the standalone page as a deliberate
  /// fleet record, rather than a form dropped onto an empty canvas.
  Widget _buildStandaloneHeader() {
    final title = isEditMode ? 'Edit Vehicle' : 'Register Vehicle';
    final description = isEditMode
        ? 'Update the identity, readiness and assignment of this fleet vehicle.'
        : 'Add a new vehicle to the Stark Group fleet in one guided pass.';

    return Container(
      key: const Key('vehicle-form-header'),
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.card,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Stack(
          children: [
            Positioned(
              right: -AppSpacing.xxl,
              bottom: -AppSpacing.xl,
              child: Icon(
                Icons.directions_car_filled,
                size: AppSpacing.xxl * 4,
                color: AppColors.onDarkBorder.withValues(alpha: 0.35),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: AppSpacing.xl + AppSpacing.s8,
                        height: AppSpacing.xl + AppSpacing.s8,
                        decoration: BoxDecoration(
                          color: AppColors.onDarkRaised,
                          borderRadius: BorderRadius.circular(AppRadius.input),
                          border: Border.all(
                            color: AppColors.onDarkRaisedBorder,
                          ),
                        ),
                        child: Icon(
                          isEditMode
                              ? Icons.edit_outlined
                              : Icons.add_road_outlined,
                          size: AppSpacing.lg,
                          color: AppColors.white,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'FLEET OPERATIONS',
                              style: AppTextStyles.micro.copyWith(
                                color: AppColors.onDarkSubtle,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              title,
                              style: AppTextStyles.h1.copyWith(
                                color: AppColors.white,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: const Key('vehicle-form-close'),
                        onPressed: _close,
                        tooltip: 'Back',
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: AppColors.white,
                        ),
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.onDarkRaised,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppRadius.input,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    description,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.onDarkSubtle,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Wrap(
                    spacing: AppSpacing.s12,
                    runSpacing: AppSpacing.s12,
                    children: [
                      _buildHeaderPill(
                        Icons.badge_outlined,
                        'Vehicle identity',
                      ),
                      _buildHeaderPill(Icons.tune_rounded, 'Operational setup'),
                      if (isEditMode)
                        _buildHeaderPill(
                          Icons.check_circle_outline,
                          'Change review',
                        )
                      else
                        _buildHeaderPill(
                          Icons.description_outlined,
                          'Documents',
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.s8,
      ),
      decoration: BoxDecoration(
        color: AppColors.onDarkRaised,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.onDarkRaisedBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: AppSpacing.s20, color: AppColors.white),
          const SizedBox(width: AppSpacing.s8),
          Flexible(
            child: Text(
              label,
              style: AppTextStyles.label.copyWith(
                color: AppColors.onDarkSubtle,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  /// A quiet three-part overview so admins know what the page covers before
  /// they reach the individual sections.
  Widget _buildJourneyStrip() {
    final steps = <_JourneyStep>[
      const _JourneyStep(
        '01',
        'Identity',
        'Registration number, make and model',
        Icons.badge_outlined,
      ),
      const _JourneyStep(
        '02',
        'Operations',
        'Readiness state and assigned driver',
        Icons.tune_rounded,
      ),
      if (isEditMode)
        const _JourneyStep(
          '03',
          'Review',
          'Confirm changes before saving',
          Icons.check_circle_outline,
        )
      else
        const _JourneyStep(
          '03',
          'Documents',
          'Optional registration and insurance files',
          Icons.description_outlined,
        ),
    ];

    return Container(
      key: const Key('vehicle-form-journey'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 600;
          final children = <Widget>[];

          for (var i = 0; i < steps.length; i++) {
            if (i > 0) {
              children.add(
                SizedBox(
                  width: compact ? 0 : AppSpacing.md,
                  height: compact ? AppSpacing.md : 0,
                ),
              );
            }
            final step = _buildJourneyStep(steps[i]);
            children.add(compact ? step : Expanded(child: step));
          }

          return compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: children,
                );
        },
      ),
    );
  }

  Widget _buildJourneyStep(_JourneyStep step) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: AppSpacing.xl,
          height: AppSpacing.xl,
          decoration: BoxDecoration(
            color: AppColors.primaryTint,
            borderRadius: BorderRadius.circular(AppRadius.input),
          ),
          child: Icon(step.icon, size: AppSpacing.lg, color: AppColors.primary),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                step.number,
                style: AppTextStyles.micro.copyWith(color: AppColors.primary),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                step.title,
                style: AppTextStyles.labelLarge.copyWith(
                  color: AppColors.deepBlue,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                step.subtitle,
                style: AppTextStyles.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStepChip(String number) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s12,
        vertical: AppSpacing.s8,
      ),
      decoration: BoxDecoration(
        color: AppColors.primaryTint,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Text(
        number,
        style: AppTextStyles.label.copyWith(color: AppColors.primary),
      ),
    );
  }

  /// The action bar stays visible while the form content scrolls beneath it.
  Widget _buildStandaloneFooter() {
    return Container(
      key: const Key('vehicle-form-footer'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: AppShadows.card,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final helper = Row(
            children: [
              const Icon(
                Icons.info_outline,
                size: AppSpacing.s20,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.s8),
              Flexible(
                child: Text(
                  'Fields marked * are required',
                  style: AppTextStyles.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );
          final cancelButton = OutlinedButton.icon(
            onPressed: _isSubmitting ? null : _close,
            icon: const Icon(Icons.close_rounded, size: AppSpacing.s20),
            label: const Text('Cancel'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: AppColors.border),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
            ),
          );
          final submitButton = ElevatedButton.icon(
            key: const Key('vehicle-form-submit'),
            onPressed: _isSubmitting ? null : _submitForm,
            icon: _isSubmitting
                ? const SizedBox.shrink()
                : Icon(
                    isEditMode ? Icons.check_rounded : Icons.add_rounded,
                    size: AppSpacing.s20,
                  ),
            label: _isSubmitting
                ? const Text('Saving...')
                : Text(
                    isEditMode ? 'Save Vehicle' : 'Register Vehicle',
                    style: AppTextStyles.labelLarge,
                  ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.surface,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.md,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
            ),
          );

          if (constraints.maxWidth < 600) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                helper,
                const SizedBox(height: AppSpacing.md),
                cancelButton,
                const SizedBox(height: AppSpacing.s12),
                submitButton,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: helper),
              cancelButton,
              const SizedBox(width: AppSpacing.md),
              submitButton,
            ],
          );
        },
      ),
    );
  }

  Widget _buildStatusChoice(String status) {
    final selected = _selectedStatus == status;
    return ChoiceChip(
      key: ValueKey('vehicle-status-$status'),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: AppSpacing.s8,
            height: AppSpacing.s8,
            decoration: BoxDecoration(
              color: _statusDotColor(status),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
          Text(
            status,
            style: AppTextStyles.labelLarge.copyWith(
              color: selected ? AppColors.deepBlue : AppColors.textPrimary,
            ),
          ),
        ],
      ),
      selected: selected,
      showCheckmark: false,
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.primaryTint,
      side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      onSelected: (value) {
        if (!value) return;
        setState(() {
          _selectedStatus = status;
          if (status == 'INACTIVE') _selectedDriverId = null;
        });
      },
    );
  }

  Color _statusDotColor(String status) {
    switch (status) {
      case 'ACTIVE':
        return AppColors.success;
      case 'MAINTENANCE':
        return AppColors.primary;
      default:
        return AppColors.textSecondary;
    }
  }

  Widget _buildInlineNotice({required String message}) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.neutralTint,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline,
            size: AppSpacing.lg,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(message, style: AppTextStyles.bodySmall)),
        ],
      ),
    );
  }

  DropdownMenuItem<int?> _buildDriverDropdownItem(DriverOption driver) {
    final isAssignedToOther =
        driver.assignedVehicleId != null &&
        driver.assignedVehicleId != currentVehicleId;
    final isExpired = driver.licenseExpiryStatus == 'EXPIRED';

    String suffix = '';
    if (isAssignedToOther) {
      suffix =
          ' • (Assigned to ${driver.assignedVehicleNumber ?? "another vehicle"})';
    } else if (isExpired) {
      suffix = ' • (License Expired)';
    }

    return DropdownMenuItem<int?>(
      value: driver.id,
      enabled: !isAssignedToOther && !isExpired,
      child: Text(
        '${driver.fullName}$suffix',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: (isAssignedToOther || isExpired)
              ? AppColors.textTertiary
              : AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _buildDriverSelection() {
    if (_isLoadingDrivers) {
      return const SkeletonBox(
        key: Key('vehicle-driver-loading'),
        width: double.infinity,
        height: 48,
      );
    }

    if (_driverLoadError != null) {
      return _buildDriverLoadError();
    }

    if (_verifiedDrivers.isEmpty) {
      return _buildNoVerifiedDrivers();
    }

    return _buildDropdownField<int?>(
      fieldKey: const Key('vehicle-driver-dropdown'),
      label: 'Assigned Driver',
      value: _selectedDriverId,
      errorText: _serverFieldErrors['driverId'],
      items: [
        const DropdownMenuItem<int?>(
          value: null,
          child: Text(
            'None (Unassigned)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        for (final driver in _verifiedDrivers) _buildDriverDropdownItem(driver),
      ],
      onChanged: (val) {
        setState(() => _selectedDriverId = val);
      },
    );
  }

  Widget _buildDriverLoadError() {
    return Container(
      key: const Key('vehicle-driver-load-error'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.dangerTint,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: AppColors.danger),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              _driverLoadError!,
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.danger),
            ),
          ),
          TextButton(
            onPressed: _loadVerifiedDrivers,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildNoVerifiedDrivers() {
    return Container(
      key: const Key('vehicle-driver-empty'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline,
            size: 18,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'No verified drivers available. Verify a driver before assigning one.',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResponsiveFieldPair({
    required Widget first,
    required Widget second,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              first,
              const SizedBox(height: AppSpacing.md),
              second,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: second),
          ],
        );
      },
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hintText,
    Key? fieldKey,
    String? errorText,
    String? Function(String?)? validator,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.labelMedium),
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          key: fieldKey,
          controller: controller,
          validator: validator,
          textCapitalization: textCapitalization,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: AppTextStyles.bodySmall,
            errorText: errorText,
            errorStyle: AppTextStyles.bodySmall.copyWith(
              color: AppColors.danger,
            ),
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              borderSide: const BorderSide(color: AppColors.primary, width: 2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              borderSide: const BorderSide(color: AppColors.danger),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              borderSide: const BorderSide(color: AppColors.danger, width: 2),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
    Key? fieldKey,
    String? errorText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.labelMedium),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<T>(
          key: fieldKey,
          initialValue: value,
          isExpanded: true,
          items: items,
          onChanged: onChanged,
          decoration: InputDecoration(
            errorText: errorText,
            errorStyle: AppTextStyles.bodySmall.copyWith(
              color: AppColors.danger,
            ),
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              borderSide: const BorderSide(color: AppColors.primary, width: 2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              borderSide: const BorderSide(color: AppColors.danger),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              borderSide: const BorderSide(color: AppColors.danger, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}

class _JourneyStep {
  final String number;
  final String title;
  final String subtitle;
  final IconData icon;

  const _JourneyStep(this.number, this.title, this.subtitle, this.icon);
}
