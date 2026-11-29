import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/driver.dart';
import '../models/driver_summary.dart';
import '../providers/auth_provider.dart';
import '../providers/driver_admin_provider.dart';
import '../services/driver_api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';
import '../widgets/app_avatar.dart';
import '../widgets/app_shell.dart';
import '../widgets/app_toast.dart';
import '../widgets/badges.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/document_link_button.dart';
import '../widgets/empty_state.dart';
import '../widgets/info_tile.dart';
import '../widgets/section_card.dart';
import '../widgets/skeletons.dart';
import '../widgets/status_stepper.dart';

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
      apiService:
          widget.apiService ??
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
      AppToast.success(
        context,
        'Driver verified successfully.',
        title: 'Driver verified',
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
              title: Text('Reject verification', style: AppTextStyles.h3),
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
                          'Give the driver a specific reason so they can correct their submission.',
                          style: AppTextStyles.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.s16),
                        TextFormField(
                          controller: reasonController,
                          maxLines: 4,
                          maxLength: 500,
                          onChanged: (_) => setDialogState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Rejection reason',
                            hintText: 'e.g. License photo is unreadable or expiration mismatch',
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
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.card),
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
        AppToast.error(
          context,
          'Driver rejected.',
          title: 'Verification rejected',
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
        AppToast.success(
          context,
          'Driver "${driver.fullName}" deleted.',
          title: 'Driver deleted',
        );
        context.go('/drivers');
      } else if (_provider.actionError != null && mounted) {
        AppToast.error(context, _provider.actionError!, title: 'Action failed');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pagePadding = MediaQuery.sizeOf(context).width < 600
        ? AppSpacing.s24
        : AppSpacing.xxl;

    return ChangeNotifierProvider.value(
      value: _provider,
      child: Consumer<DriverAdminProvider>(
        builder: (context, provider, _) {
          if (provider.isLoadingDetail) {
            return Padding(
              padding: EdgeInsets.all(pagePadding),
              child: AppEntrance(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SkeletonCard(height: 160),
                    const SizedBox(height: AppSpacing.s16),
                    Text(
                      'Loading driver details…',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
              ),
            );
          }

          if (provider.detailError != null) {
            return Center(
              child: Padding(
                padding: EdgeInsets.all(pagePadding),
                child: EmptyState(
                  icon: Icons.error_outline_rounded,
                  title: 'Unable to Load Driver',
                  message: provider.detailError!,
                  actionLabel: 'Retry',
                  actionIcon: Icons.refresh_rounded,
                  onAction: () => provider.loadDriverDetail(widget.driverId),
                ),
              ),
            );
          }

          final driver = provider.selectedDriver;
          if (driver == null) {
            return Center(
              child: Padding(
                padding: EdgeInsets.all(pagePadding),
                child: EmptyState(
                  icon: Icons.person_off_outlined,
                  title: 'Driver not found',
                  message: 'This driver record is no longer available.',
                  actionLabel: 'Back to drivers',
                  actionIcon: Icons.arrow_back_rounded,
                  onAction: () => context.go('/drivers'),
                ),
              ),
            );
          }

          final assigned = driver.assignedVehicle;

          return SingleChildScrollView(
            key: const Key('driver-detail-scroll-view'),
            controller: ShellScrollController.maybeOf(context),
            padding: EdgeInsets.symmetric(
              horizontal: pagePadding,
              vertical: AppSpacing.s24,
            ),
            child: AppEntrance(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildPageBar(driver),
                  const SizedBox(height: AppSpacing.md),
                  _buildHero(driver),
                  const SizedBox(height: AppSpacing.xl),

                  if (driver.isRejected && driver.rejectionReason != null) ...[
                    _buildRejectionBanner(driver.rejectionReason!),
                    const SizedBox(height: AppSpacing.s16),
                  ],

                  if (provider.actionError != null) ...[
                    _buildActionErrorBanner(provider.actionError!),
                    const SizedBox(height: AppSpacing.s16),
                  ],

                  SectionCard(
                    title: 'Verification timeline',
                    helperText: 'Review state supplied by the driver record.',
                    icon: Icons.verified_user_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        StatusStepper(
                          verificationStatus: driver.verificationStatus,
                        ),
                        const SizedBox(height: AppSpacing.s16),
                        _buildReviewMeta(driver),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s20),

                  SectionCard(
                    title: 'Driver details',
                    helperText:
                        'Identity, contact, licence and audit information.',
                    icon: Icons.badge_outlined,
                    child: _InfoGrid(
                      tiles: [
                        InfoTile(
                          label: 'Driver ID',
                          value: driver.id.toString(),
                        ),
                        InfoTile(
                          label: 'User ID',
                          value: driver.userId?.toString() ?? '—',
                        ),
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
                          label: 'Submitted',
                          value: _formatTimestamp(driver.submittedAt),
                        ),
                        InfoTile(
                          label: 'Verified',
                          value: _formatTimestamp(driver.verifiedAt),
                        ),
                        InfoTile(
                          label: 'Verified By',
                          value: driver.verifiedByName ?? '—',
                        ),
                        InfoTile(
                          label: 'Created',
                          value: _formatTimestamp(driver.createdAt),
                        ),
                        InfoTile(
                          label: 'Last Updated',
                          value: _formatTimestamp(driver.updatedAt),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s20),

                  SectionCard(
                    title: 'Driving license document',
                    helperText:
                        'Uploaded proof used to review this driver record.',
                    icon: Icons.description_outlined,
                    child: Container(
                      padding: const EdgeInsets.all(AppSpacing.s16),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(AppRadius.input),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.description_outlined,
                            color: AppColors.primary,
                            size: AppSpacing.s24,
                          ),
                          const SizedBox(width: AppSpacing.s12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  driver.licenseDocumentFileName ??
                                      'No document uploaded',
                                  style: AppTextStyles.body.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  driver.licenseDocumentContentType ??
                                      'No file type recorded',
                                  style: AppTextStyles.label.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (driver.licenseDocumentUrl != null &&
                              driver.licenseDocumentUrl!.isNotEmpty)
                            DocumentLinkButton(
                              url: driver.licenseDocumentUrl,
                              buttonKey: const Key(
                                'driver-detail-license-document-open',
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s20),

                  SectionCard(
                    title: 'Assigned vehicle',
                    helperText:
                        'Fleet vehicle currently operated by this driver.',
                    icon: Icons.directions_car_filled,
                    trailing: assigned != null
                        ? FilledButton.icon(
                            key: const Key('driver-detail-view-vehicle-button'),
                            onPressed: () =>
                                context.go('/vehicles/${assigned.id}'),
                            icon: const Icon(
                              Icons.arrow_forward_rounded,
                              size: AppSpacing.s16,
                            ),
                            label: Text(
                              MediaQuery.sizeOf(context).width < 600
                                  ? 'View'
                                  : 'View vehicle',
                            ),
                          )
                        : null,
                    child: assigned != null
                        ? _AssignedVehicleCard(vehicle: assigned)
                        : Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.s8,
                            ),
                            child: Text(
                              'No vehicle is currently assigned to this driver.',
                              style: AppTextStyles.bodySmall,
                            ),
                          ),
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  _buildActionBar(driver, provider.isActionRunning),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPageBar(Driver driver) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;
        final back = compact
            ? IconButton(
                onPressed: () => context.go('/drivers'),
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: 'Back to drivers',
              )
            : OutlinedButton.icon(
                onPressed: () => context.go('/drivers'),
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  size: AppSpacing.s20,
                ),
                label: const Text('Back to drivers'),
              );

        return Row(
          children: [
            back,
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Text(
                'Driver record',
                style: AppTextStyles.label,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s12,
                vertical: AppSpacing.s8,
              ),
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                borderRadius: BorderRadius.circular(AppRadius.input),
                border: Border.all(color: AppColors.primaryTintBorder),
              ),
              child: Text(
                '#${driver.id}',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHero(Driver driver) {
    return Container(
      key: const Key('driver-detail-header'),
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
          final narrow = constraints.maxWidth < 700;
          final identity = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'DRIVER PROFILE',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.onDarkSubtle,
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                driver.fullName,
                style: AppTextStyles.h2.copyWith(color: AppColors.white),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.s12),
              Text(
                [driver.phone, driver.email]
                    .where((value) => value != null && value.isNotEmpty)
                    .join('  •  '),
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.onDarkSubtle,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          );

          final avatar = AppAvatar(
            name: driver.fullName,
            imageUrl: driver.profilePictureUrl,
            size: AvatarSize.large,
            heroTag: 'driver-avatar-${driver.id}',
            onDark: true,
          );

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              avatar,
              SizedBox(width: narrow ? AppSpacing.s16 : AppSpacing.s24),
              Expanded(child: identity),
            ],
          );
        },
      ),
    );
  }

  Widget _buildRejectionBanner(String reason) {
    return Container(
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
            Icons.gpp_bad_outlined,
            color: AppColors.danger,
            size: AppSpacing.s20,
          ),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Rejection reason',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(reason, style: AppTextStyles.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s12),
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
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewMeta(Driver driver) {
    return Wrap(
      spacing: AppSpacing.s24,
      runSpacing: AppSpacing.s12,
      children: [
        _MetaItem(
          label: 'Submitted',
          value: _formatTimestamp(driver.submittedAt),
        ),
        _MetaItem(
          label: 'Verified',
          value: _formatTimestamp(driver.verifiedAt),
        ),
        _MetaItem(label: 'Reviewer', value: driver.verifiedByName ?? '—'),
      ],
    );
  }

  Widget _buildActionBar(Driver driver, bool isActionRunning) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 700;
        return Container(
          key: const Key('driver-detail-actions'),
          padding: EdgeInsets.all(compact ? AppSpacing.s16 : AppSpacing.s20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.border),
            boxShadow: AppShadows.card,
          ),
          child: Wrap(
            spacing: AppSpacing.s12,
            runSpacing: AppSpacing.s12,
            alignment: compact
                ? WrapAlignment.start
                : WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: () => context.go('/drivers'),
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  size: AppSpacing.s20,
                ),
                label: Text(compact ? 'Back' : 'Back to Drivers'),
              ),
              Wrap(
                spacing: AppSpacing.s12,
                runSpacing: AppSpacing.s12,
                children: [
                  if (driver.isPending)
                    FilledButton.icon(
                      onPressed: isActionRunning ? null : _handleVerify,
                      icon: const Icon(
                        Icons.check_circle_rounded,
                        size: AppSpacing.s20,
                      ),
                      label: const Text('Verify Driver'),
                    ),
                  if (driver.isPending || driver.isVerified)
                    OutlinedButton.icon(
                      onPressed: isActionRunning ? null : _handleReject,
                      icon: const Icon(
                        Icons.cancel_rounded,
                        size: AppSpacing.s20,
                        color: AppColors.danger,
                      ),
                      label: const Text(
                        'Reject Driver',
                        style: TextStyle(color: AppColors.danger),
                      ),
                    ),
                  FilledButton.tonalIcon(
                    onPressed: () => context.go('/drivers/${driver.id}/edit'),
                    icon: const Icon(Icons.edit_outlined, size: AppSpacing.s20),
                    label: const Text('Edit Driver'),
                  ),
                  OutlinedButton.icon(
                    onPressed: isActionRunning
                        ? null
                        : () => _handleDelete(driver),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: AppSpacing.s20,
                      color: AppColors.danger,
                    ),
                    label: const Text(
                      'Delete',
                      style: TextStyle(color: AppColors.danger),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  static String _formatTimestamp(DateTime? value) {
    if (value == null) return '—';
    return DateFormat('yyyy-MM-dd HH:mm').format(value.toLocal());
  }
}

class _AssignedVehicleCard extends StatelessWidget {
  final AssignedVehicle vehicle;

  const _AssignedVehicleCard({required this.vehicle});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final icon = Container(
          width: AppSpacing.s48,
          height: AppSpacing.s48,
          decoration: BoxDecoration(
            color: AppColors.primaryTint,
            borderRadius: BorderRadius.circular(AppRadius.input),
          ),
          child: const Icon(
            Icons.drive_eta_rounded,
            color: AppColors.primary,
            size: AppSpacing.s24,
          ),
        );

        final details = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('CURRENTLY ASSIGNED', style: AppTextStyles.label),
            const SizedBox(height: AppSpacing.s4),
            Text(
              vehicle.vehicleNumber,
              style: AppTextStyles.h3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              '${vehicle.brand} ${vehicle.model}',
              style: AppTextStyles.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        );

        return Container(
          padding: const EdgeInsets.all(AppSpacing.s16),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(AppRadius.input),
            border: Border.all(color: AppColors.border),
          ),
          child: constraints.maxWidth < 520
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    icon,
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(child: details),
                  ],
                )
              : Row(
                  children: [
                    icon,
                    const SizedBox(width: AppSpacing.s16),
                    Expanded(child: details),
                  ],
                ),
        );
      },
    );
  }
}

class _MetaItem extends StatelessWidget {
  final String label;
  final String value;

  const _MetaItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 96),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.s4),
          Text(
            value,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoGrid extends StatelessWidget {
  final List<InfoTile> tiles;

  const _InfoGrid({required this.tiles});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 760 ? 3 : (width >= 480 ? 2 : 1);
        final gap = AppSpacing.s12;
        final itemWidth = (width - (gap * (columns - 1))) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final tile in tiles) SizedBox(width: itemWidth, child: tile),
          ],
        );
      },
    );
  }
}
