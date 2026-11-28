import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/driver.dart';
import '../providers/auth_provider.dart';
import '../providers/driver_admin_provider.dart';
import '../services/driver_api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_avatar.dart';
import '../widgets/badges.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/info_tile.dart';
import '../widgets/section_card.dart';
import '../widgets/skeletons.dart';

class DriverDetailScreen extends StatefulWidget {
  final int driverId;
  final DriverApiService? apiService;

  const DriverDetailScreen({
    super.key,
    required this.driverId,
    this.apiService,
  });

  @override
  State<DriverDetailScreen> createState() => _DriverDetailScreenState();
}

class _DriverDetailScreenState extends State<DriverDetailScreen> {
  late final DriverAdminProvider _provider;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _provider = DriverAdminProvider(
      apiService: widget.apiService ??
          DriverApiService(
            tokenGetter: () => auth.token,
            onUnauthorized: () => auth.handleSessionExpired(),
            onSlowStateChanged: (slow) => auth.setServerWakingUp(slow),
          ),
      authProvider: auth,
    );
    _provider.loadDriverDetail(widget.driverId);
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  Future<void> _handleVerify() async {
    final success = await _provider.verifyDriver(widget.driverId);
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Driver verified successfully.'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Future<void> _handleReject() async {
    final reasonController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final maxHeight = MediaQuery.of(dialogCtx).size.height * 0.8;
            return AlertDialog(
              title: const Text('Reject Driver Verification'),
              content: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Please provide a specific rejection reason so the driver can correct their submission.',
                          style: AppTextStyles.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.s16),
                        TextFormField(
                          controller: reasonController,
                          maxLines: 4,
                          maxLength: 500,
                          onChanged: (_) => setDialogState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Rejection Reason',
                            hintText:
                                'e.g. License photo is unreadable or expiration mismatch',
                          ),
                          validator: (val) {
                            final text = val?.trim() ?? '';
                            if (text.length < 5) {
                              return 'Reason must be at least 5 characters';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.of(dialogCtx).pop(true);
                    }
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.danger,
                    foregroundColor: AppColors.white,
                  ),
                  child: const Text('Reject Driver'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true && mounted) {
      final success = await _provider.rejectDriver(
        widget.driverId,
        reasonController.text,
      );
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Driver rejected.'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _handleDelete(Driver driver) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Delete Driver',
      message:
          'Are you sure you want to permanently delete "${driver.fullName}"? This action cannot be undone.',
      confirmLabel: 'Delete Driver',
      destructive: true,
    );

    if (confirmed && mounted) {
      final success = await _provider.deleteDriver(driver.id);
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Driver "${driver.fullName}" deleted.'),
            backgroundColor: AppColors.success,
          ),
        );
        context.go('/drivers');
      } else if (_provider.actionError != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_provider.actionError!),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Consumer<DriverAdminProvider>(
        builder: (context, provider, _) {
          if (provider.isLoadingDetail) {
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
                    'Loading driver details…',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySmall,
                  ),
                ],
              ),
            );
          }

          if (provider.detailError != null) {
            return Center(
              child: EmptyState(
                icon: Icons.error_outline_rounded,
                title: 'Unable to Load Driver',
                message: provider.detailError!,
                actionLabel: 'Retry',
                actionIcon: Icons.refresh_rounded,
                onAction: () => provider.loadDriverDetail(widget.driverId),
              ),
            );
          }

          final driver = provider.selectedDriver;
          if (driver == null) {
            return const Center(child: Text('Driver not found.'));
          }

          final assigned = driver.assignedVehicle;

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s24,
              vertical: AppSpacing.s24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Header Card (Avatar, Hero, Name, Badges)
                Container(
                  padding: const EdgeInsets.all(AppSpacing.s24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: AppColors.border),
                    boxShadow: AppShadows.card,
                  ),
                  child: Row(
                    children: [
                      AppAvatar(
                        name: driver.fullName,
                        imageUrl: driver.profilePictureUrl,
                        size: AvatarSize.large,
                        heroTag: 'driver-avatar-${driver.id}',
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
                                VerificationBadge(
                                  status: driver.verificationStatus,
                                ),
                                if (driver.licenseExpiryStatus != null)
                                  ExpiryBadge(
                                    status: driver.licenseExpiryStatus!,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s20),

                // Rejection details if rejected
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
                          size: 20,
                        ),
                        const SizedBox(width: AppSpacing.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Rejection Reason',
                                style: AppTextStyles.body.copyWith(
                                  color: AppColors.danger,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.s4),
                              Text(
                                driver.rejectionReason!,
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

                // Action Error if any
                if (provider.actionError != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.s12),
                    decoration: BoxDecoration(
                      color: AppColors.dangerTint,
                      borderRadius: BorderRadius.circular(AppRadius.input),
                      border: Border.all(color: AppColors.danger),
                    ),
                    child: Text(
                      provider.actionError!,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                ],

                // Driver Details Two-Column Grid
                SectionCard(
                  title: 'Driver Details',
                  helperText: 'Verified driver credentials and personal records.',
                  child: LayoutBuilder(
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
                        InfoTile(
                          label: 'Residential Address',
                          value: driver.address ?? '—',
                        ),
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
                        InfoTile(
                          label: 'Submitted At',
                          value: driver.submittedAt != null
                              ? driver.submittedAt!
                                  .toLocal()
                                  .toString()
                                  .substring(0, 16)
                              : '—',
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
                ),
                const SizedBox(height: AppSpacing.s20),

                // Assigned Vehicle Card
                SectionCard(
                  title: 'Assigned Vehicle',
                  helperText: 'Vehicle currently operated by this driver.',
                  icon: Icons.directions_car_filled,
                  trailing: assigned != null
                      ? FilledButton.icon(
                          onPressed: () => context.go('/vehicles/${assigned.id}'),
                          icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                          label: const Text('View Vehicle'),
                        )
                      : null,
                  child: assigned != null
                      ? Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.primaryTint,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.input),
                              ),
                              child: const Icon(
                                Icons.drive_eta_rounded,
                                color: AppColors.primary,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.s16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    assigned.vehicleNumber,
                                    style: AppTextStyles.h2,
                                  ),
                                  Text(
                                    '${assigned.brand} ${assigned.model}',
                                    style: AppTextStyles.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : const Padding(
                          padding: EdgeInsets.symmetric(vertical: AppSpacing.s8),
                          child: Text(
                            'No vehicle currently assigned to this driver.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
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
                      OutlinedButton.icon(
                        onPressed: () => context.go('/drivers'),
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text('Back to Drivers'),
                      ),
                      Wrap(
                        spacing: AppSpacing.s12,
                        children: [
                          if (driver.isPending)
                            FilledButton.icon(
                              onPressed: provider.isActionRunning
                                  ? null
                                  : _handleVerify,
                              icon: const Icon(Icons.check_circle_rounded,
                                  size: 18),
                              label: const Text('Verify Driver'),
                            ),
                          if (driver.isPending || driver.isVerified)
                            OutlinedButton.icon(
                              onPressed: provider.isActionRunning
                                  ? null
                                  : _handleReject,
                              icon: const Icon(Icons.cancel_rounded,
                                  size: 18, color: AppColors.danger),
                              label: const Text('Reject Driver',
                                  style: TextStyle(color: AppColors.danger)),
                            ),
                          FilledButton.tonalIcon(
                            onPressed: () =>
                                context.go('/drivers/${driver.id}/edit'),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text('Edit Driver'),
                          ),
                          OutlinedButton.icon(
                            onPressed: provider.isActionRunning
                                ? null
                                : () => _handleDelete(driver),
                            icon: const Icon(Icons.delete_outline_rounded,
                                size: 18, color: AppColors.danger),
                            label: const Text('Delete',
                                style: TextStyle(color: AppColors.danger)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
