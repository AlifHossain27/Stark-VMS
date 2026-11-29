import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/driver.dart';
import '../models/presign_response.dart';
import '../providers/driver_admin_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';
import '../widgets/app_shell.dart';
import '../widgets/app_toast.dart';
import '../widgets/document_link_button.dart';
import '../widgets/section_card.dart';
import '../widgets/skeletons.dart';
import '../widgets/upload_field.dart';

class DriverFormScreen extends StatefulWidget {
  final int? driverId;

  const DriverFormScreen({super.key, this.driverId});

  bool get isEditing => driverId != null;

  @override
  State<DriverFormScreen> createState() => _DriverFormScreenState();
}

class _DriverFormScreenState extends State<DriverFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _dobController = TextEditingController();
  final _addressController = TextEditingController();
  final _licenseNumberController = TextEditingController();
  final _licenseExpiryController = TextEditingController();

  String? _uploadId;
  String? _licenseUploadId;
  String? _existingPictureUrl;
  String? _existingLicenseUrl;
  String? _existingLicenseName;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initData());
  }

  Future<void> _initData() async {
    final provider = context.read<DriverAdminProvider>();
    provider.clearErrors();

    if (widget.isEditing) {
      if (provider.selectedDriver?.id != widget.driverId) {
        await provider.loadDriverDetail(widget.driverId!);
      }
      final driver = provider.selectedDriver;
      if (driver != null && mounted) {
        _populateFields(driver);
      }
    }
    if (mounted) {
      setState(() => _initialized = true);
    }
  }

  void _populateFields(Driver driver) {
    _fullNameController.text = driver.fullName;
    _emailController.text = driver.email ?? '';
    _phoneController.text = driver.phone ?? '';
    _dobController.text = driver.dateOfBirth ?? '';
    _addressController.text = driver.address ?? '';
    _licenseNumberController.text = driver.licenseNumber ?? '';
    _licenseExpiryController.text = driver.licenseExpiryDate ?? '';
    _existingPictureUrl = driver.profilePictureUrl;
    _existingLicenseUrl = driver.licenseDocumentUrl;
    _existingLicenseName = driver.licenseDocumentFileName;
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _dobController.dispose();
    _addressController.dispose();
    _licenseNumberController.dispose();
    _licenseExpiryController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({
    required TextEditingController controller,
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
  }) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: AppColors.cardBackground,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      controller.text = DateFormat('yyyy-MM-dd').format(picked);
    }
  }

  void _handleBack() {
    if (widget.isEditing) {
      context.go('/drivers/${widget.driverId}');
    } else {
      context.go('/drivers');
    }
  }

  Future<void> _handleSubmit() async {
    final provider = context.read<DriverAdminProvider>();
    provider.clearErrors();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (!widget.isEditing && (_uploadId == null || _uploadId!.isEmpty)) {
      AppToast.error(
        context,
        'Please upload a profile photo for the new driver',
        title: 'Photo required',
      );
      return;
    }

    if (!widget.isEditing &&
        (_licenseUploadId == null || _licenseUploadId!.isEmpty)) {
      AppToast.error(
        context,
        'Please upload a driving license document for the new driver',
        title: 'License document required',
      );
      return;
    }

    final data = <String, dynamic>{
      'fullName': _fullNameController.text.trim(),
      'phone': _phoneController.text.trim(),
      'dateOfBirth': _dobController.text.trim(),
      'address': _addressController.text.trim(),
      'licenseNumber': _licenseNumberController.text.trim().toUpperCase(),
      'licenseExpiryDate': _licenseExpiryController.text.trim(),
      if (_emailController.text.trim().isNotEmpty)
        'email': _emailController.text.trim().toLowerCase(),
      if (_uploadId != null && _uploadId!.isNotEmpty)
        'profilePictureUploadId': _uploadId,
      if (_licenseUploadId != null && _licenseUploadId!.isNotEmpty)
        'licenseDocumentUploadId': _licenseUploadId,
    };

    if (widget.isEditing) {
      final success = await provider.updateDriver(widget.driverId!, data);
      if (success != null && mounted) {
        AppToast.success(
          context,
          'Driver updated successfully',
          title: 'Driver updated',
        );
        context.go('/drivers/${widget.driverId}');
      }
    } else {
      final created = await provider.createDriver(data);
      if (created != null && mounted) {
        AppToast.success(
          context,
          'Driver created successfully',
          title: 'Driver created',
        );
        context.go('/drivers/${created.id}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DriverAdminProvider>();

    if (widget.isEditing && provider.isLoadingDetail && !_initialized) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: AppEntrance(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SkeletonCard(height: 320),
                const SizedBox(height: AppSpacing.s16),
                Text('Loading driver record…', style: AppTextStyles.bodySmall),
              ],
            ),
          ),
        ),
      );
    }

    final pagePadding = MediaQuery.sizeOf(context).width < 600
        ? AppSpacing.s24
        : AppSpacing.xxl;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              key: const Key('driver-form-scroll-view'),
              controller: ShellScrollController.maybeOf(context),
              padding: EdgeInsets.symmetric(vertical: pagePadding),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: pagePadding),
                    child: AppEntrance(
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildHeader(),
                            const SizedBox(height: AppSpacing.xl),

                            if (provider.actionError != null) ...[
                              _buildActionErrorBanner(provider.actionError!),
                              const SizedBox(height: AppSpacing.lg),
                            ],

                            SectionCard(
                              title: 'Profile photo',
                              helperText: widget.isEditing
                                  ? 'Upload a new photo to replace the current picture.'
                                  : 'A clear profile picture is required for new driver records.',
                              icon: Icons.photo_camera_outlined,
                              child: Center(
                                child: UploadField(
                                  label: 'Driver Photo',
                                  purpose: UploadPurpose.profilePicture,
                                  isAvatar: true,
                                  initialFileUrl: _existingPictureUrl,
                                  onUploadSuccess: (uploadId, fileUrl) {
                                    setState(() {
                                      _uploadId = uploadId;
                                      _existingPictureUrl = fileUrl;
                                    });
                                  },
                                  onRemove: () {
                                    setState(() => _uploadId = null);
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xl),

                            SectionCard(
                              title: 'Personal information',
                              helperText:
                                  'Contact details and identity records.',
                              icon: Icons.person_outline_rounded,
                              child: _buildFieldGrid(
                                fields: [
                                  _buildTextField(
                                    controller: _fullNameController,
                                    label: 'Full Name *',
                                    hintText: 'e.g. John Doe',
                                    errorText: provider.fieldErrors['fullName'],
                                    validator: (v) {
                                      if (v == null || v.trim().isEmpty) {
                                        return 'Full name is required';
                                      }
                                      if (v.trim().length < 2 ||
                                          v.trim().length > 100) {
                                        return 'Must be between 2 and 100 characters';
                                      }
                                      return null;
                                    },
                                  ),
                                  _buildTextField(
                                    controller: _emailController,
                                    label: 'Email (Optional)',
                                    hintText: 'driver@example.com',
                                    keyboardType: TextInputType.emailAddress,
                                    errorText: provider.fieldErrors['email'],
                                    validator: (v) {
                                      if (v != null &&
                                          v.trim().isNotEmpty &&
                                          !v.contains('@')) {
                                        return 'Please enter a valid email address';
                                      }
                                      return null;
                                    },
                                  ),
                                  _buildTextField(
                                    controller: _phoneController,
                                    label: 'Phone Number *',
                                    hintText: '+880 1712 345678',
                                    keyboardType: TextInputType.phone,
                                    errorText: provider.fieldErrors['phone'],
                                    validator: (v) {
                                      if (v == null || v.trim().isEmpty) {
                                        return 'Phone number is required';
                                      }
                                      if (v.trim().length < 7 ||
                                          v.trim().length > 20) {
                                        return 'Phone must be between 7 and 20 characters';
                                      }
                                      return null;
                                    },
                                  ),
                                  _buildDateField(
                                    controller: _dobController,
                                    label: 'Date of Birth (Must be 18+) *',
                                    hintText: 'YYYY-MM-DD',
                                    errorText:
                                        provider.fieldErrors['dateOfBirth'],
                                    onTap: () {
                                      final now = DateTime.now();
                                      final maxDate = DateTime(
                                        now.year - 18,
                                        now.month,
                                        now.day,
                                      );
                                      _pickDate(
                                        controller: _dobController,
                                        initialDate: maxDate,
                                        firstDate: DateTime(1940),
                                        lastDate: maxDate,
                                      );
                                    },
                                    validator: (v) {
                                      if (v == null || v.trim().isEmpty) {
                                        return 'Date of birth is required';
                                      }
                                      try {
                                        final dob = DateTime.parse(v.trim());
                                        final now = DateTime.now();
                                        final eighteenYearsAgo = DateTime(
                                          now.year - 18,
                                          now.month,
                                          now.day,
                                        );
                                        if (dob.isAfter(eighteenYearsAgo)) {
                                          return 'Driver must be at least 18 years old';
                                        }
                                      } catch (_) {
                                        return 'Format must be YYYY-MM-DD';
                                      }
                                      return null;
                                    },
                                  ),
                                  _buildTextField(
                                    controller: _addressController,
                                    label: 'Residential Address *',
                                    hintText: 'House, Street, City',
                                    maxLines: 2,
                                    errorText: provider.fieldErrors['address'],
                                    validator: (v) {
                                      if (v == null || v.trim().isEmpty) {
                                        return 'Address is required';
                                      }
                                      if (v.trim().length > 255) {
                                        return 'Address cannot exceed 255 characters';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xl),

                            SectionCard(
                              title: 'Driving licence',
                              helperText: 'Official permit details and a readable document.',
                              icon: Icons.credit_card_outlined,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildFieldGrid(
                                    fields: [
                                      _buildTextField(
                                        controller: _licenseNumberController,
                                        label: 'License Number *',
                                        hintText: 'e.g. DL-987654321',
                                        textCapitalization:
                                            TextCapitalization.characters,
                                        errorText: provider
                                            .fieldErrors['licenseNumber'],
                                        validator: (v) {
                                          if (v == null || v.trim().isEmpty) {
                                            return 'License number is required';
                                          }
                                          if (v.trim().length > 50) {
                                            return 'License number cannot exceed 50 characters';
                                          }
                                          return null;
                                        },
                                      ),
                                      _buildDateField(
                                        controller: _licenseExpiryController,
                                        label: 'License Expiry Date *',
                                        hintText: 'YYYY-MM-DD',
                                        errorText: provider
                                            .fieldErrors['licenseExpiryDate'],
                                        onTap: () {
                                          final now = DateTime.now();
                                          _pickDate(
                                            controller:
                                                _licenseExpiryController,
                                            initialDate: now.add(
                                              const Duration(days: 365),
                                            ),
                                            firstDate: DateTime(2000),
                                            lastDate: DateTime(2050),
                                          );
                                        },
                                        validator: (v) {
                                          if (v == null || v.trim().isEmpty) {
                                            return 'License expiry date is required';
                                          }
                                          try {
                                            DateTime.parse(v.trim());
                                          } catch (_) {
                                            return 'Format must be YYYY-MM-DD';
                                          }
                                          return null;
                                        },
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.s16),
                                  UploadField(
                                    label: widget.isEditing
                                        ? 'Driving license document (replace optional)'
                                        : 'Driving license document (Required)',
                                    purpose: UploadPurpose.licenseDocument,
                                    initialFileUrl: _existingLicenseUrl,
                                    initialFileName: _existingLicenseName,
                                    showRemove: false,
                                    errorText: provider
                                        .fieldErrors['licenseDocumentUploadId'],
                                    onUploadSuccess: (uploadId, fileUrl) {
                                      setState(() {
                                        _licenseUploadId = uploadId;
                                        _existingLicenseUrl = fileUrl;
                                      });
                                    },
                                    onOpen:
                                        _existingLicenseUrl != null &&
                                            _existingLicenseUrl!.isNotEmpty
                                        ? () => DocumentLinkButton.open(
                                            context,
                                            _existingLicenseUrl,
                                          )
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xxl * 2),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: _buildActionBar(provider.isActionRunning, pagePadding),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      key: const Key('driver-form-header'),
      width: double.infinity,
      padding: EdgeInsets.all(
        MediaQuery.sizeOf(context).width < 600
            ? AppSpacing.s24
            : AppSpacing.s32,
      ),
      decoration: BoxDecoration(
        gradient: AppColors.ctaGradient,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.card,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 560;
          final backButton = IconButton(
            onPressed: _handleBack,
            icon: const Icon(Icons.arrow_back_rounded, color: AppColors.white),
            tooltip: 'Back',
          );

          final identity = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ADMIN  •  DRIVER RECORD',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.onDarkSubtle,
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                widget.isEditing ? 'Edit Driver' : 'Register New Driver',
                style: AppTextStyles.h2.copyWith(color: AppColors.white),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                widget.isEditing
                    ? 'Update profile details and license information.'
                    : 'Create a verified driver profile in the fleet system.',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.onDarkSubtle,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          );

          final modeChip = Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s12,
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
                const Icon(
                  Icons.badge_outlined,
                  color: AppColors.white,
                  size: AppSpacing.s20,
                ),
                const SizedBox(width: AppSpacing.s8),
                Text(
                  widget.isEditing ? 'EDIT MODE' : 'NEW RECORD',
                  style: AppTextStyles.label.copyWith(color: AppColors.white),
                ),
              ],
            ),
          );

          if (narrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    backButton,
                    const SizedBox(width: AppSpacing.s8),
                    Expanded(child: identity),
                  ],
                ),
                const SizedBox(height: AppSpacing.s16),
                Align(alignment: Alignment.centerLeft, child: modeChip),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              backButton,
              const SizedBox(width: AppSpacing.s16),
              Expanded(child: identity),
              const SizedBox(width: AppSpacing.s16),
              modeChip,
            ],
          );
        },
      ),
    );
  }

  Widget _buildActionErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.dangerTint,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.danger),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.danger,
            size: AppSpacing.s20,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldGrid({required List<Widget> fields}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 640 ? 2 : 1;
        final gap = AppSpacing.s16;
        final itemWidth = columns == 1
            ? constraints.maxWidth
            : (constraints.maxWidth - gap) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final field in fields)
              SizedBox(width: itemWidth, child: field),
          ],
        );
      },
    );
  }

  Widget _buildActionBar(bool isActionRunning, double pagePadding) {
    return Container(
      key: const Key('driver-form-actions'),
      padding: EdgeInsets.symmetric(
        horizontal: pagePadding,
        vertical: AppSpacing.s16,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: AppShadows.card,
      ),
      child: Wrap(
        alignment: WrapAlignment.end,
        spacing: AppSpacing.s12,
        runSpacing: AppSpacing.s12,
        children: [
          OutlinedButton.icon(
            onPressed: isActionRunning ? null : _handleBack,
            icon: const Icon(Icons.close_rounded, size: AppSpacing.s20),
            label: const Text('Cancel'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.md,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
            ),
          ),
          FilledButton.icon(
            key: const Key('driver-form-submit-button'),
            onPressed: isActionRunning ? null : _handleSubmit,
            icon: const Icon(Icons.save_outlined, size: AppSpacing.s20),
            label: Text(widget.isEditing ? 'Save Changes' : 'Create Driver'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.cardBackground,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.md,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hintText,
    String? errorText,
    String? Function(String?)? validator,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization textCapitalization = TextCapitalization.none,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.labelMedium),
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          controller: controller,
          validator: validator,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          maxLines: maxLines,
          decoration: InputDecoration(
            hintText: hintText,
            errorText: errorText,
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
          ),
        ),
      ],
    );
  }

  Widget _buildDateField({
    required TextEditingController controller,
    required String label,
    required String hintText,
    required VoidCallback onTap,
    String? errorText,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.labelMedium),
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          controller: controller,
          readOnly: true,
          onTap: onTap,
          validator: validator,
          decoration: InputDecoration(
            hintText: hintText,
            errorText: errorText,
            suffixIcon: const Icon(
              Icons.calendar_today,
              size: AppSpacing.s20,
              color: AppColors.textSecondary,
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
          ),
        ),
      ],
    );
  }
}
