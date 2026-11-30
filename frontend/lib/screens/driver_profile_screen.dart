import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/driver.dart';
import '../models/presign_response.dart';
import '../providers/auth_provider.dart';
import '../providers/driver_profile_provider.dart';
import '../services/driver_api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_avatar.dart';
import '../widgets/app_shell.dart';
import '../widgets/app_toast.dart';
import '../widgets/badges.dart';
import '../widgets/document_link_button.dart';
import '../widgets/empty_state.dart';
import '../widgets/info_tile.dart';
import '../widgets/section_card.dart';
import '../widgets/skeletons.dart';
import '../widgets/status_stepper.dart';
import '../widgets/upload_field.dart';

class DriverProfileScreen extends StatefulWidget {
  final DriverApiService? apiService;

  const DriverProfileScreen({super.key, this.apiService});

  @override
  State<DriverProfileScreen> createState() => _DriverProfileScreenState();
}

class _DriverProfileScreenState extends State<DriverProfileScreen> {
  late final DriverProfileProvider _provider;

  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _dobController = TextEditingController();
  final _addressController = TextEditingController();
  final _licenseNumberController = TextEditingController();
  final _licenseExpiryController = TextEditingController();

  String? _newProfilePictureUploadId;
  String? _newLicenseDocumentUploadId;
  bool _isUploadingPicture = false;
  bool _isUploadingLicenseDocument = false;
  bool _hasPopulatedControllers = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _provider = DriverProfileProvider(
      apiService:
          widget.apiService ??
          DriverApiService(
            tokenGetter: () => auth.token,
            onUnauthorized: () => auth.handleSessionExpired(),
            onSlowStateChanged: (slow) => auth.setServerWakingUp(slow),
          ),
      authProvider: auth,
    );
    _provider.loadProfile();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _dobController.dispose();
    _addressController.dispose();
    _licenseNumberController.dispose();
    _licenseExpiryController.dispose();
    _provider.dispose();
    super.dispose();
  }

  void _populateControllers(Driver driver) {
    _fullNameController.text = driver.fullName;
    _phoneController.text = driver.phone ?? '';
    _dobController.text = driver.dateOfBirth ?? '';
    _addressController.text = driver.address ?? '';
    _licenseNumberController.text = driver.licenseNumber ?? '';
    _licenseExpiryController.text = driver.licenseExpiryDate ?? '';
  }

  Future<void> _selectDate(
    BuildContext context,
    TextEditingController controller, {
    required bool isDateOfBirth,
  }) async {
    final now = DateTime.now();
    final DateTime initialDate;
    final DateTime firstDate;
    final DateTime lastDate;

    if (isDateOfBirth) {
      initialDate = DateTime(now.year - 20, now.month, now.day);
      firstDate = DateTime(1930);
      lastDate = DateTime(now.year - 18, now.month, now.day);
    } else {
      initialDate = DateTime(now.year + 2, now.month, now.day);
      firstDate = DateTime(2000);
      lastDate = DateTime(2050);
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );

    if (picked != null) {
      final formatter = DateFormat('yyyy-MM-dd');
      controller.text = formatter.format(picked);
    }
  }

  Future<void> _submitForm(Driver driver) async {
    if (!_formKey.currentState!.validate()) return;

    if (_isUploadingPicture || _isUploadingLicenseDocument) {
      AppToast.info(
        context,
        'Please wait for the upload to finish.',
        title: 'Upload in progress',
      );
      return;
    }

    final hasExistingPic =
        driver.profilePictureUrl != null &&
        driver.profilePictureUrl!.isNotEmpty;
    if (!hasExistingPic && _newProfilePictureUploadId == null) {
      AppToast.error(
        context,
        'A profile picture is required to submit your profile.',
        title: 'Profile picture required',
      );
      return;
    }

    final hasExistingLicense =
        driver.licenseDocumentUrl != null &&
        driver.licenseDocumentUrl!.isNotEmpty;
    if (!hasExistingLicense && _newLicenseDocumentUploadId == null) {
      AppToast.error(
        context,
        'A driving license document is required to submit your profile.',
        title: 'License document required',
      );
      return;
    }

    final body = <String, dynamic>{
      'fullName': _fullNameController.text.trim(),
      'phone': _phoneController.text.trim(),
      'dateOfBirth': _dobController.text.trim(),
      'address': _addressController.text.trim(),
      'licenseNumber': _licenseNumberController.text.trim().toUpperCase(),
      'licenseExpiryDate': _licenseExpiryController.text.trim(),
    };

    if (_newProfilePictureUploadId != null) {
      body['profilePictureUploadId'] = _newProfilePictureUploadId;
    }
    if (_newLicenseDocumentUploadId != null) {
      body['licenseDocumentUploadId'] = _newLicenseDocumentUploadId;
    }

    final success = await _provider.updateProfile(body);
    if (success && mounted) {
      setState(() {
        _newProfilePictureUploadId = null;
        _newLicenseDocumentUploadId = null;
      });
      AppToast.success(
        context,
        driver.isVerified
            ? 'Your profile changes have been saved.'
            : 'Profile submitted successfully!',
        title: driver.isVerified ? 'Profile updated' : 'Profile submitted',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Consumer<DriverProfileProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            // SkeletonCard's inner column needs ~128px; a single 160px card
            // leaves room for it instead of overflowing its own fixed height.
            return const Padding(
              padding: EdgeInsets.all(AppSpacing.s24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SkeletonCard(height: 160),
                  SizedBox(height: AppSpacing.s16),
                  Text(
                    'Loading driver profile…',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySmall,
                  ),
                ],
              ),
            );
          }

          if (provider.errorMessage != null && provider.driver == null) {
            return Center(
              child: EmptyState(
                icon: Icons.error_outline_rounded,
                title: 'Unable to Load Profile',
                message: provider.errorMessage!,
                actionLabel: 'Retry',
                actionIcon: Icons.refresh_rounded,
                onAction: provider.loadProfile,
              ),
            );
          }

          final driver = provider.driver;
          if (driver == null) {
            return const Center(child: Text('Driver profile not found.'));
          }

          if (!_hasPopulatedControllers) {
            _populateControllers(driver);
            _hasPopulatedControllers = true;
          }

          final isPending = driver.isPending && !provider.isEditingPending;
          final isVerified = driver.isVerified;

          return SingleChildScrollView(
            controller: ShellScrollController.maybeOf(context),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s24,
              vertical: AppSpacing.s24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Stepper Header Card
                Container(
                  padding: const EdgeInsets.all(AppSpacing.s24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: AppColors.border),
                    boxShadow: AppShadows.card,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          // Flexible (not Expanded) lets the title wrap on
                          // narrow screens instead of squeezing the badge.
                          Flexible(
                            child: Text(
                              'Driver Verification',
                              style: AppTextStyles.h2,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.s12),
                          Flexible(
                            // scaleDown keeps the badge inside its share of
                            // the row even if the status label is long.
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: VerificationBadge(
                                status: driver.verificationStatus,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s20),
                      StatusStepper(
                        verificationStatus: driver.verificationStatus,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s20),

                // Rejection Reason Banner
                if (driver.isRejected && driver.rejectionReason != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.s16),
                    decoration: BoxDecoration(
                      color: AppColors.dangerTint,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(color: AppColors.danger),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.cancel_outlined,
                          color: AppColors.danger,
                          size: 22,
                        ),
                        const SizedBox(width: AppSpacing.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Verification Rejected',
                                style: AppTextStyles.h3.copyWith(
                                  color: AppColors.danger,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.s4),
                              Text(
                                driver.rejectionReason!,
                                style: AppTextStyles.body.copyWith(
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.s8),
                              Text(
                                'Please fix the highlighted issues and resubmit for verification.',
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s20),
                ],

                // Error message from provider
                if (provider.errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.s12),
                    decoration: BoxDecoration(
                      color: AppColors.dangerTint,
                      borderRadius: BorderRadius.circular(AppRadius.input),
                      border: Border.all(color: AppColors.danger),
                    ),
                    child: Text(
                      provider.errorMessage!,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                ],

                // Content by state: PENDING (read-only with edit)
                if (isPending) ...[
                  _buildPendingView(context, driver, provider),
                ] else if (isVerified) ...[
                  // VERIFIED: profile card + editable contact/photo + assigned vehicle
                  _buildVerifiedView(context, driver, provider),
                ] else ...[
                  // INCOMPLETE or REJECTED or Editing Pending: Active Form
                  _buildEditableForm(context, driver, provider),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildPendingView(
    BuildContext context,
    Driver driver,
    DriverProfileProvider provider,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Pending Notice Banner
        Container(
          padding: const EdgeInsets.all(AppSpacing.s16),
          decoration: BoxDecoration(
            color: AppColors.primaryTint,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.primary),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.hourglass_top_rounded,
                color: AppColors.primary,
                size: 24,
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Waiting for Admin Verification',
                      style: AppTextStyles.h3.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      'Your profile details have been submitted. An administrator will review your credentials shortly.',
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => provider.setEditingPending(true),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Edit Details'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s20),

        // Read-only Details Grid
        SectionCard(
          title: 'Submitted Information',
          helperText: 'Review your submitted driver credentials.',
          child: Column(
            children: [
              Center(
                child: AppAvatar(
                  name: driver.fullName,
                  imageUrl: driver.profilePictureUrl,
                  size: AvatarSize.large,
                ),
              ),
              const SizedBox(height: AppSpacing.s24),
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 600;
                  final tiles = [
                    InfoTile(label: 'Full Name', value: driver.fullName),
                    InfoTile(label: 'Phone', value: driver.phone ?? '—'),
                    InfoTile(label: 'Email', value: driver.email ?? '—'),
                    InfoTile(
                      label: 'Date of Birth',
                      value: driver.dateOfBirth ?? '—',
                    ),
                    InfoTile(label: 'Address', value: driver.address ?? '—'),
                    InfoTile(
                      label: 'License Number',
                      value: driver.licenseNumber ?? '—',
                    ),
                    InfoTile(
                      label: 'License Expiry',
                      value: driver.licenseExpiryDate ?? '—',
                      trailing: driver.licenseExpiryStatus != null
                          ? ExpiryBadge(status: driver.licenseExpiryStatus!)
                          : null,
                    ),
                  ];
                  if (compact) {
                    return Column(
                      children: [
                        for (int i = 0; i < tiles.length; i++) ...[
                          tiles[i],
                          if (i < tiles.length - 1)
                            const SizedBox(height: AppSpacing.s16),
                        ],
                      ],
                    );
                  }
                  return GridView.count(
                    crossAxisCount: 2,
                    crossAxisSpacing: AppSpacing.s16,
                    mainAxisSpacing: AppSpacing.s16,
                    shrinkWrap: true,
                    childAspectRatio: 3.2,
                    physics: const NeverScrollableScrollPhysics(),
                    children: tiles,
                  );
                },
              ),
              const SizedBox(height: AppSpacing.s16),
              _buildLicenseDocumentSummary(driver, locked: false),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVerifiedView(
    BuildContext context,
    Driver driver,
    DriverProfileProvider provider,
  ) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Card with Avatar and Badges
          SectionCard(
            child: Row(
              children: [
                AppAvatar(
                  name: driver.fullName,
                  imageUrl: driver.profilePictureUrl,
                  size: AvatarSize.large,
                ),
                const SizedBox(width: AppSpacing.s24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(driver.fullName, style: AppTextStyles.h1),
                      const SizedBox(height: AppSpacing.s8),
                      Wrap(
                        spacing: AppSpacing.s8,
                        runSpacing: AppSpacing.s8,
                        children: [
                          const VerificationBadge(status: 'VERIFIED'),
                          if (driver.licenseExpiryStatus != null)
                            ExpiryBadge(status: driver.licenseExpiryStatus!),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s20),

          // Assigned Vehicle Card
          if (driver.assignedVehicle != null) ...[
            SectionCard(
              title: 'My Assigned Vehicle',
              helperText: 'You are authorized to operate this vehicle.',
              icon: Icons.directions_car_filled,
              trailing: FilledButton.icon(
                onPressed: () => context.go('/driver/vehicle'),
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: const Text('View Vehicle Details'),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.primaryTint,
                      borderRadius: BorderRadius.circular(AppRadius.input),
                    ),
                    child: const Icon(
                      Icons.drive_eta_rounded,
                      color: AppColors.primary,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          driver.assignedVehicle!.vehicleNumber,
                          style: AppTextStyles.h2,
                        ),
                        Text(
                          '${driver.assignedVehicle!.brand} ${driver.assignedVehicle!.model}',
                          style: AppTextStyles.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s20),
          ],

          // Locked identity fields + editable contact and license renewal fields
          SectionCard(
            title: 'Personal & Contact Information',
            helperText:
                'Phone, address, profile picture and license expiry date can be changed while verified.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: UploadField(
                    purpose: UploadPurpose.profilePicture,
                    variant: UploadFieldVariant.profilePicture,
                    initialFileUrl: driver.profilePictureUrl,
                    initialFileName: driver.fullName,
                    onUploadingStateChanged: (uploading) =>
                        setState(() => _isUploadingPicture = uploading),
                    onUploaded: (result) {
                      setState(() {
                        _newProfilePictureUploadId = result?.uploadId;
                      });
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.s24),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 600;
                    Widget pair(Widget left, Widget right) {
                      if (compact) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            left,
                            const SizedBox(height: AppSpacing.s16),
                            right,
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: left),
                          const SizedBox(width: AppSpacing.s16),
                          Expanded(child: right),
                        ],
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        pair(
                          InfoTile(
                            label: 'Full Name',
                            value: driver.fullName,
                            isLocked: true,
                          ),
                          InfoTile(
                            label: 'Work Email',
                            value: driver.email ?? '—',
                            isLocked: true,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s16),
                        pair(
                          InfoTile(
                            label: 'Date of Birth',
                            value: driver.dateOfBirth ?? '—',
                            isLocked: true,
                          ),
                          InfoTile(
                            label: 'License Number',
                            value: driver.licenseNumber ?? '—',
                            isLocked: true,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s16),
                        pair(
                          TextFormField(
                            key: const Key(
                              'driver-profile-license-expiry-field',
                            ),
                            controller: _licenseExpiryController,
                            readOnly: true,
                            onTap: () => _selectDate(
                              context,
                              _licenseExpiryController,
                              isDateOfBirth: false,
                            ),
                            decoration: InputDecoration(
                              labelText: 'License Expiry Date (Editable)',
                              hintText: 'YYYY-MM-DD',
                              prefixIcon: const Icon(
                                Icons.event_available_outlined,
                                size: 20,
                              ),
                              suffixIcon: const Icon(
                                Icons.calendar_today_rounded,
                                size: 18,
                              ),
                              errorText:
                                  provider.fieldErrors['licenseExpiryDate'],
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'License expiry date is required';
                              }
                              return null;
                            },
                          ),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            decoration: InputDecoration(
                              labelText: 'Phone Number (Editable)',
                              prefixIcon: const Icon(
                                Icons.phone_outlined,
                                size: 20,
                              ),
                              errorText: provider.fieldErrors['phone'],
                            ),
                            validator: (val) {
                              final text = val?.trim() ?? '';
                              if (text.isEmpty) return 'Phone is required';
                              if (!RegExp(r'^[0-9+\-()\s]{7,20}$')
                                  .hasMatch(text)) {
                                return 'Enter a valid phone number (7-20 characters)';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.s16),
                _buildAddressField(
                  controller: _addressController,
                  errorText: provider.fieldErrors['address'],
                ),
                const SizedBox(height: AppSpacing.s24),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: provider.isSaving
                        ? null
                        : () => _submitForm(driver),
                    icon: provider.isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : const Icon(Icons.save_rounded, size: 18),
                    label: const Text('Save Changes'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s20),
          SectionCard(
            title: 'Driving license document',
            helperText:
                'Upload a clear replacement when your license is renewed. The current file stays until the new upload completes.',
            icon: Icons.description_outlined,
            child: UploadField(
              key: const Key('driver-profile-license-upload'),
              label: 'Driving license document (PDF, JPEG or PNG)',
              purpose: UploadPurpose.licenseDocument,
              initialFileUrl: driver.licenseDocumentUrl,
              initialFileName: driver.licenseDocumentFileName,
              showRemove: false,
              errorText: provider.fieldErrors['licenseDocumentUploadId'],
              onUploadingStateChanged: (uploading) =>
                  setState(() => _isUploadingLicenseDocument = uploading),
              onUploaded: (result) {
                setState(() {
                  _newLicenseDocumentUploadId = result?.uploadId;
                });
              },
              onOpen:
                  driver.licenseDocumentUrl != null &&
                      driver.licenseDocumentUrl!.isNotEmpty
                  ? () => DocumentLinkButton.open(
                      context,
                      driver.licenseDocumentUrl,
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditableForm(
    BuildContext context,
    Driver driver,
    DriverProfileProvider provider,
  ) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Personal Details Card
          SectionCard(
            title: 'Personal Information',
            helperText:
                'Provide your personal information and a clear profile photo.',
            icon: Icons.person_outline_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: UploadField(
                    purpose: UploadPurpose.profilePicture,
                    variant: UploadFieldVariant.profilePicture,
                    initialFileUrl: driver.profilePictureUrl,
                    initialFileName: driver.fullName,
                    onUploadingStateChanged: (uploading) =>
                        setState(() => _isUploadingPicture = uploading),
                    onUploaded: (result) {
                      setState(() {
                        _newProfilePictureUploadId = result?.uploadId;
                      });
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.s24),
                TextFormField(
                  controller: _fullNameController,
                  decoration: InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: const Icon(Icons.badge_outlined, size: 20),
                    errorText: provider.fieldErrors['fullName'],
                  ),
                  validator: (val) {
                    final text = val?.trim() ?? '';
                    if (text.isEmpty) return 'Full name is required';
                    if (text.length < 2 || text.length > 100) {
                      return 'Must be between 2 and 100 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.s16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 600;
                    final dobField = TextFormField(
                      controller: _dobController,
                      readOnly: true,
                      onTap: () => _selectDate(
                        context,
                        _dobController,
                        isDateOfBirth: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Date of Birth (Must be 18+)',
                        hintText: 'YYYY-MM-DD',
                        prefixIcon: const Icon(Icons.cake_outlined, size: 20),
                        suffixIcon: const Icon(
                          Icons.calendar_today_rounded,
                          size: 18,
                        ),
                        errorText: provider.fieldErrors['dateOfBirth'],
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Date of birth is required';
                        }
                        final parsed = DateTime.tryParse(val.trim());
                        if (parsed == null) return 'Enter a valid date';
                        final now = DateTime.now();
                        final age =
                            now.year -
                            parsed.year -
                            ((now.month > parsed.month ||
                                    (now.month == parsed.month &&
                                        now.day >= parsed.day))
                                ? 0
                                : 1);
                        if (age < 18) {
                          return 'Driver must be at least 18 years old';
                        }
                        return null;
                      },
                    );
                    final phoneField = TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: 'Phone Number',
                        hintText: '+880 1700 000000',
                        prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                        errorText: provider.fieldErrors['phone'],
                      ),
                      validator: (val) {
                        final text = val?.trim() ?? '';
                        if (text.isEmpty) return 'Phone is required';
                        if (!RegExp(r'^[0-9+\-()\s]{7,20}$').hasMatch(text)) {
                          return 'Enter a valid phone number (7-20 chars)';
                        }
                        return null;
                      },
                    );
                    if (compact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          dobField,
                          const SizedBox(height: AppSpacing.s16),
                          phoneField,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: dobField),
                        const SizedBox(width: AppSpacing.s16),
                        Expanded(child: phoneField),
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.s16),
                _buildAddressField(
                  controller: _addressController,
                  errorText: provider.fieldErrors['address'],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s20),

          // 2. License Details Card
          SectionCard(
            title: 'Driver License Credentials',
            helperText: 'Ensure your license details and document are exact and readable.',
            icon: Icons.card_membership_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 600;
                    final licenseField = TextFormField(
                      controller: _licenseNumberController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        labelText: 'License Number',
                        hintText: 'DL-12345678',
                        prefixIcon: const Icon(
                          Icons.credit_card_outlined,
                          size: 20,
                        ),
                        errorText: provider.fieldErrors['licenseNumber'],
                      ),
                      validator: (val) {
                        final text = val?.trim() ?? '';
                        if (text.isEmpty) return 'License number is required';
                        if (text.length > 50) return 'Maximum 50 characters';
                        return null;
                      },
                    );
                    final expiryField = TextFormField(
                      controller: _licenseExpiryController,
                      readOnly: true,
                      onTap: () => _selectDate(
                        context,
                        _licenseExpiryController,
                        isDateOfBirth: false,
                      ),
                      decoration: InputDecoration(
                        labelText: 'License Expiry Date',
                        hintText: 'YYYY-MM-DD',
                        prefixIcon: const Icon(
                          Icons.event_available_outlined,
                          size: 20,
                        ),
                        suffixIcon: const Icon(
                          Icons.calendar_today_rounded,
                          size: 18,
                        ),
                        errorText: provider.fieldErrors['licenseExpiryDate'],
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'License expiry date is required';
                        }
                        return null;
                      },
                    );
                    if (compact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          licenseField,
                          const SizedBox(height: AppSpacing.s16),
                          expiryField,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: licenseField),
                        const SizedBox(width: AppSpacing.s16),
                        Expanded(child: expiryField),
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.s16),
                UploadField(
                  label: 'Driving license document (Required)',
                  purpose: UploadPurpose.licenseDocument,
                  initialFileUrl: driver.licenseDocumentUrl,
                  initialFileName: driver.licenseDocumentFileName,
                  showRemove: false,
                  errorText: provider.fieldErrors['licenseDocumentUploadId'],
                  onUploadingStateChanged: (uploading) =>
                      setState(() => _isUploadingLicenseDocument = uploading),
                  onUploaded: (result) {
                    setState(() {
                      _newLicenseDocumentUploadId = result?.uploadId;
                    });
                  },
                  onOpen:
                      driver.licenseDocumentUrl != null &&
                          driver.licenseDocumentUrl!.isNotEmpty
                      ? () => DocumentLinkButton.open(
                          context,
                          driver.licenseDocumentUrl,
                        )
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s20),

          // 3. Contact & Account Info Card
          SectionCard(
            title: 'Account Binding',
            helperText:
                'Driver accounts are linked to your Stark registration email.',
            icon: Icons.alternate_email_rounded,
            child: InfoTile(
              label: 'Linked Account Email',
              value: driver.email ?? '—',
              isLocked: true,
              lockedTooltip: 'Email cannot be changed after registration',
            ),
          ),
          const SizedBox(height: AppSpacing.s32),

          // Sticky Bottom Action Bar
          Container(
            padding: const EdgeInsets.all(AppSpacing.s16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
              boxShadow: AppShadows.card,
            ),
            child: Wrap(
              spacing: AppSpacing.s12,
              runSpacing: AppSpacing.s12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (driver.isPending)
                  TextButton(
                    onPressed: () => provider.setEditingPending(false),
                    child: const Text('Cancel Edit'),
                  )
                else
                  const SizedBox.shrink(),
                FilledButton.icon(
                  onPressed: provider.isSaving
                      ? null
                      : () => _submitForm(driver),
                  icon: provider.isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: const Text('Submit for verification'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddressField({
    required TextEditingController controller,
    required String? errorText,
  }) {
    return TextFormField(
      key: const Key('driver-profile-address-field'),
      controller: controller,
      keyboardType: TextInputType.streetAddress,
      textInputAction: TextInputAction.newline,
      minLines: 2,
      maxLines: 3,
      decoration: InputDecoration(
        labelText: 'Residential Address',
        hintText: 'House, Road, City',
        alignLabelWithHint: true,
        prefixIcon: const Icon(Icons.home_outlined, size: 20),
        errorText: errorText,
      ),
      validator: (val) {
        final text = val?.trim() ?? '';
        if (text.isEmpty) return 'Address is required';
        if (text.length > 255) return 'Address cannot exceed 255 characters';
        return null;
      },
    );
  }

  Widget _buildLicenseDocumentSummary(Driver driver, {required bool locked}) {
    final hasDocument =
        driver.licenseDocumentUrl != null &&
        driver.licenseDocumentUrl!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(
            hasDocument
                ? Icons.description_outlined
                : Icons.upload_file_outlined,
            color: hasDocument ? AppColors.primary : AppColors.textSecondary,
            size: AppSpacing.s24,
          ),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasDocument
                      ? (driver.licenseDocumentFileName ?? 'Driving license')
                      : 'No license document uploaded',
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  locked
                      ? 'Locked while verified'
                      : (driver.licenseDocumentContentType ??
                            'PDF, JPEG, or PNG up to 5 MB'),
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (hasDocument)
            DocumentLinkButton(
              url: driver.licenseDocumentUrl,
              buttonKey: const Key('driver-license-document-open'),
            ),
        ],
      ),
    );
  }
}
