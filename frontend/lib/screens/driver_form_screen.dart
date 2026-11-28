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
  String? _existingPictureUrl;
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

  Future<void> _handleSubmit() async {
    final provider = context.read<DriverAdminProvider>();
    provider.clearErrors();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (!widget.isEditing && (_uploadId == null || _uploadId!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload a profile photo for the new driver'),
          backgroundColor: AppColors.danger,
        ),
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
    };

    if (widget.isEditing) {
      final success = await provider.updateDriver(widget.driverId!, data);
      if (success != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Driver updated successfully'),
            backgroundColor: AppColors.success,
          ),
        );
        context.go('/drivers/${widget.driverId}');
      }
    } else {
      final created = await provider.createDriver(data);
      if (created != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Driver created successfully'),
            backgroundColor: AppColors.success,
          ),
        );
        context.go('/drivers/${created.id}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DriverAdminProvider>();

    if (widget.isEditing && provider.isLoadingDetail && !_initialized) {
      return const Scaffold(
        body: Center(child: SkeletonCard(height: 360)),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Column(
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
                                icon: const Icon(Icons.arrow_back),
                                onPressed: () {
                                  if (widget.isEditing) {
                                    context.go('/drivers/${widget.driverId}');
                                  } else {
                                    context.go('/drivers');
                                  }
                                },
                                tooltip: 'Back',
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  widget.isEditing
                                      ? 'Edit Driver'
                                      : 'Register New Driver',
                                  style: AppTextStyles.h1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            widget.isEditing
                                ? 'Update driver profile details and license information.'
                                : 'Create a verified driver profile directly in the fleet system.',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xl),

                          // Action error banner
                          if (provider.actionError != null) ...[
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              decoration: BoxDecoration(
                                color: AppColors.dangerTint,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color: AppColors.danger.withValues(alpha: 0.3)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.error_outline,
                                      color: AppColors.danger),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Text(
                                      provider.actionError!,
                                      style: AppTextStyles.bodyMedium
                                          .copyWith(color: AppColors.danger),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],

                          // Profile Picture Section
                          SectionCard(
                            title: 'Profile Photo',
                            helperText: widget.isEditing
                                ? 'Upload a new photo to replace the current picture.'
                                : 'A clear profile picture is required for new driver records.',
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
                                  setState(() {
                                    _uploadId = null;
                                  });
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xl),

                          // Personal Information Section
                          SectionCard(
                            title: 'Personal Information',
                            helperText:
                                'Driver contact and identity details.',
                            child: Column(
                              children: [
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
                                const SizedBox(height: AppSpacing.lg),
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
                                const SizedBox(height: AppSpacing.lg),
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
                                const SizedBox(height: AppSpacing.lg),
                                _buildDateField(
                                  controller: _dobController,
                                  label: 'Date of Birth (Must be 18+) *',
                                  hintText: 'YYYY-MM-DD',
                                  errorText:
                                      provider.fieldErrors['dateOfBirth'],
                                  onTap: () {
                                    final now = DateTime.now();
                                    final maxDate = DateTime(
                                        now.year - 18, now.month, now.day);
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
                                          now.year - 18, now.month, now.day);
                                      if (dob.isAfter(eighteenYearsAgo)) {
                                        return 'Driver must be at least 18 years old';
                                      }
                                    } catch (_) {
                                      return 'Format must be YYYY-MM-DD';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: AppSpacing.lg),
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

                          // License Information Section
                          SectionCard(
                            title: 'Driving License',
                            helperText:
                                'Official driving permit number and expiration date.',
                            child: Column(
                              children: [
                                _buildTextField(
                                  controller: _licenseNumberController,
                                  label: 'License Number *',
                                  hintText: 'e.g. DL-987654321',
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  errorText:
                                      provider.fieldErrors['licenseNumber'],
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
                                const SizedBox(height: AppSpacing.lg),
                                _buildDateField(
                                  controller: _licenseExpiryController,
                                  label: 'License Expiry Date *',
                                  hintText: 'YYYY-MM-DD',
                                  errorText: provider
                                      .fieldErrors['licenseExpiryDate'],
                                  onTap: () {
                                    final now = DateTime.now();
                                    _pickDate(
                                      controller: _licenseExpiryController,
                                      initialDate: now.add(
                                          const Duration(days: 365)),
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
                          ),
                          const SizedBox(height: 100), // padding for sticky bar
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
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      offset: const Offset(0, -2),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.sm,
                  children: [
                    OutlinedButton(
                      onPressed: provider.isActionRunning
                          ? null
                          : () {
                              if (widget.isEditing) {
                                context.go('/drivers/${widget.driverId}');
                              } else {
                                context.go('/drivers');
                              }
                            },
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
                    ),
                    ElevatedButton(
                      onPressed:
                          provider.isActionRunning ? null : _handleSubmit,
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
                      child: provider.isActionRunning
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.cardBackground,
                              ),
                            )
                          : Text(
                              widget.isEditing
                                  ? 'Save Changes'
                                  : 'Create Driver',
                              style: AppTextStyles.labelLarge.copyWith(
                                color: AppColors.cardBackground,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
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
            suffixIcon: const Icon(Icons.calendar_today, size: 20),
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppColors.primary, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}
