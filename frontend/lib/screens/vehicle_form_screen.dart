import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/driver.dart';
import '../models/vehicle.dart';
import '../providers/auth_provider.dart';
import '../providers/vehicle_provider.dart';
import '../services/api_exception.dart';
import '../services/driver_api_service.dart';
import '../services/vehicle_api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';
import '../widgets/app_toast.dart';
import '../widgets/badges.dart';
import '../widgets/section_card.dart';
import '../widgets/skeletons.dart';

class VehicleFormScreen extends StatefulWidget {
  final Vehicle? vehicle;
  final int? vehicleId;
  final bool showAppBar;
  final bool isModal;
  final VehicleApiService? vehicleApiService;
  final DriverApiService? driverApiService;

  const VehicleFormScreen({
    super.key,
    this.vehicle,
    this.vehicleId,
    this.showAppBar = true,
    this.isModal = false,
    this.vehicleApiService,
    this.driverApiService,
  });

  @override
  State<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends State<VehicleFormScreen> {
  final _formKey = GlobalKey<FormState>();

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
        setState(() =>
            _driverLoadError = 'Unable to load verified drivers. Please try again.');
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
    if (widget.isModal) {
      Navigator.of(context).pop(false);
      return;
    }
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
    if (widget.isModal) {
      Navigator.of(context).pop(true);
      return;
    }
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
        if (mounted) {
          _finishSuccess(
            'Vehicle ${created.vehicleNumber} created successfully!',
            navigateTo: '/vehicles/${created.id}',
          );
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

  @override
  Widget build(BuildContext context) {
    if (_isLoadingVehicle) {
      if (widget.isModal) {
        return const Center(child: SkeletonCard(height: 320));
      }
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: SkeletonCard(height: 400)),
      );
    }

    if (widget.isModal) return _buildModalView();

    final formView = Column(
      children: [
        Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.xxl),
                  child: AppEntrance(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header
                          Row(
                            children: [
                              IconButton(
                                key: const Key('vehicle-form-close'),
                                icon: Icon(
                                  widget.isModal
                                      ? Icons.close_rounded
                                      : Icons.arrow_back,
                                ),
                                onPressed: _close,
                                tooltip: widget.isModal ? 'Close' : 'Back',
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Flexible(
                                child: Text(
                                  isEditMode
                                      ? 'Edit Vehicle'
                                      : 'Register Vehicle',
                                  style: AppTextStyles.h1,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            isEditMode
                                ? 'Update vehicle attributes, status, and assigned driver.'
                                : 'Add a new vehicle to the Stark Group fleet.',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xl),

                          // Error banner
                          if (_errorMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              decoration: BoxDecoration(
                                color: AppColors.dangerTint,
                                borderRadius: BorderRadius.circular(AppRadius.input),
                                border: Border.all(
                                  color: AppColors.danger.withValues(
                                    alpha: 0.3,
                                  ),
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
                          SectionCard(
                            title: 'Vehicle Identification',
                            helperText: 'Official registration number, brand, model, and company.',
                            child: Column(
                              children: [
                                _buildTextField(
                                  fieldKey: const Key('vehicle-number-field'),
                                  controller: _vehicleNumberController,
                                  label: 'Vehicle Number *',
                                  hintText: 'e.g. DHA-11-2233',
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  errorText:
                                      _serverFieldErrors['vehicleNumber'],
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
                          const SizedBox(height: AppSpacing.xl),

                          // Operational Status Section
                          SectionCard(
                            title: 'Operational Status',
                            helperText:
                                'Current fleet readiness state of the vehicle.',
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: AppSpacing.md,
                                  runSpacing: AppSpacing.sm,
                                  children: _statusValues.map((s) {
                                    final selected = _selectedStatus == s;
                                    return ChoiceChip(
                                      key: ValueKey('vehicle-status-$s'),
                                      label: Wrap(
                                        spacing: AppSpacing.sm,
                                        runSpacing: AppSpacing.xs,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          StatusBadge(status: s),
                                          Text(
                                            s,
                                            maxLines: 1,
                                            softWrap: true,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                      selected: selected,
                                      onSelected: (val) {
                                        if (val) {
                                          setState(() {
                                            _selectedStatus = s;
                                            if (s == 'INACTIVE') {
                                              _selectedDriverId = null;
                                            }
                                          });
                                        }
                                      },
                                      selectedColor: AppColors.primaryTint,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.input,
                                        ),
                                        side: BorderSide(
                                          color: selected
                                              ? AppColors.primary
                                              : AppColors.border,
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                                if (_selectedStatus == 'INACTIVE') ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    'Setting a vehicle to INACTIVE automatically removes its assigned driver.',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xl),

                          // Driver Assignment Section
                          SectionCard(
                            title: 'Driver Assignment',
                            helperText: 'Assign an onboarding-verified driver to this vehicle.',
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (_selectedStatus == 'INACTIVE') ...[
                                  Container(
                                    padding: const EdgeInsets.all(
                                      AppSpacing.md,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(AppRadius.input),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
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
                                            'Driver assignment is disabled while the vehicle is INACTIVE.',
                                            style: AppTextStyles.bodySmall
                                                .copyWith(
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ] else ...[
                                  _buildDriverSelection(),
                                ],
                              ],
                            ),
                          ),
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

              // Sticky Bottom Action Bar
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xxl,
                  vertical: AppSpacing.lg,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  border: const Border(
                    top: BorderSide(color: AppColors.border),
                  ),
                  boxShadow: AppShadows.card,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final cancelButton = OutlinedButton(
                      onPressed: _isSubmitting ? null : _close,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xl,
                          vertical: AppSpacing.md,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.input),
                        ),
                      ),
                      child: const Text('Cancel'),
                    );
                    final submitButton = ElevatedButton(
                      key: const Key('vehicle-form-submit'),
                      onPressed: _isSubmitting ? null : _submitForm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.cardBackground,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xxl,
                          vertical: AppSpacing.md,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.input),
                        ),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.cardBackground,
                              ),
                            )
                          : Text(
                              isEditMode ? 'Save Vehicle' : 'Register Vehicle',
                              style: AppTextStyles.labelLarge.copyWith(
                                color: AppColors.cardBackground,
                              ),
                            ),
                    );

                    if (constraints.maxWidth < 600) {
                      return Wrap(
                        alignment: WrapAlignment.end,
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.sm,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [cancelButton, submitButton],
                      );
                    }
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        cancelButton,
                        const SizedBox(width: AppSpacing.md),
                        submitButton,
                      ],
                    );
                  },
                ),
      ),
    ],
  );

    if (widget.isModal) return formView;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: formView,
        ),
      ),
    );
  }

  Widget _buildModalView() {
    return Column(
      key: const Key('vehicle-form-modal'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildModalHeader(),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => FocusScope.of(context).unfocus(),
            child: SingleChildScrollView(
              key: const Key('vehicle-form-body'),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.xl,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_errorMessage != null) ...[
                      _buildModalErrorBanner(_errorMessage!),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                    _buildFormSection(
                      sectionKey: const Key('vehicle-form-section-identity'),
                      icon: Icons.directions_car_outlined,
                      title: 'Vehicle details',
                      helperText:
                          'Registration information used across the fleet.',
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
                        const SizedBox(height: AppSpacing.md),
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
                        const SizedBox(height: AppSpacing.md),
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
                                setState(() => _selectedVehicleType = val);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const Divider(height: 1, color: AppColors.border),
                    const SizedBox(height: AppSpacing.lg),
                    _buildFormSection(
                      sectionKey: const Key('vehicle-form-section-status'),
                      icon: Icons.bolt_outlined,
                      title: 'Operational status',
                      helperText:
                          'Current fleet readiness state of the vehicle.',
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
                            message:
                                'Driver assignment is cleared automatically for INACTIVE vehicles.',
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const Divider(height: 1, color: AppColors.border),
                    const SizedBox(height: AppSpacing.lg),
                    _buildFormSection(
                      sectionKey: const Key('vehicle-form-section-driver'),
                      icon: Icons.person_outline_rounded,
                      title: 'Driver assignment',
                      helperText:
                          'Assign an onboarding-verified driver to this vehicle.',
                      children: [
                        if (_selectedStatus == 'INACTIVE')
                          _buildInlineNotice(
                            message:
                                'Driver assignment is unavailable while the vehicle is INACTIVE.',
                          )
                        else
                          _buildDriverSelection(),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        _buildModalFooter(),
      ],
    );
  }

  Widget _buildModalHeader() {
    return Container(
      key: const Key('vehicle-form-header'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          bottom: BorderSide(color: AppColors.border),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppSpacing.xl + AppSpacing.s8,
            height: AppSpacing.xl + AppSpacing.s8,
            decoration: BoxDecoration(
              color: AppColors.primaryTint,
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: Icon(
              isEditMode ? Icons.edit_outlined : Icons.add_road_outlined,
              size: AppSpacing.s20,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEditMode ? 'Edit vehicle' : 'Register vehicle',
                  style: AppTextStyles.h3,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  isEditMode
                      ? 'Update the details, status, and driver assignment.'
                      : 'Add a new vehicle to the Stark Group fleet.',
                  style: AppTextStyles.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            key: const Key('vehicle-form-close'),
            onPressed: _close,
            tooltip: 'Close',
            icon: const Icon(
              Icons.close_rounded,
              size: AppSpacing.lg,
              color: AppColors.textSecondary,
            ),
            style: IconButton.styleFrom(
              backgroundColor: AppColors.background,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModalFooter() {
    return Container(
      key: const Key('vehicle-form-footer'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.md,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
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
                    isEditMode ? 'Save changes' : 'Register vehicle',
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

          if (constraints.maxWidth < 520) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                cancelButton,
                const SizedBox(height: AppSpacing.s12),
                submitButton,
              ],
            );
          }
          return Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              cancelButton,
              const SizedBox(width: AppSpacing.md),
              submitButton,
            ],
          );
        },
      ),
    );
  }

  Widget _buildFormSection({
    required Key sectionKey,
    required IconData icon,
    required String title,
    required String helperText,
    required List<Widget> children,
  }) {
    return Column(
      key: sectionKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: AppSpacing.xl,
              height: AppSpacing.xl,
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
              child: Icon(
                icon,
                size: AppSpacing.lg,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.h3),
                  const SizedBox(height: AppSpacing.xs),
                  Text(helperText, style: AppTextStyles.bodySmall),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        ...children,
      ],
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
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.border,
      ),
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
          Expanded(
            child: Text(message, style: AppTextStyles.bodySmall),
          ),
        ],
      ),
    );
  }

  Widget _buildModalErrorBanner(String message) {
    return Container(
      key: const Key('vehicle-form-error'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.danger),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppSpacing.xl,
            height: AppSpacing.xl,
            decoration: BoxDecoration(
              color: AppColors.dangerTint,
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: const Icon(
              Icons.error_outline,
              size: AppSpacing.lg,
              color: AppColors.danger,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.danger,
              ),
            ),
          ),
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
        for (final driver in _verifiedDrivers)
          _buildDriverDropdownItem(driver),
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
