import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/driver_summary.dart';
import '../models/vehicle.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'app_avatar.dart';
import 'badges.dart';
import 'info_tile.dart';
import 'section_card.dart';

class VehicleDetailsDialog extends StatelessWidget {
  static const double maxWidth = 720;

  final Vehicle vehicle;

  const VehicleDetailsDialog({super.key, required this.vehicle});

  static Future<void> show(BuildContext context, Vehicle vehicle) {
    return showDialog<void>(
      context: context,
      builder: (_) => VehicleDetailsDialog(vehicle: vehicle),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    final dialogWidth = (screen.width - (2 * AppSpacing.s16))
        .clamp(0.0, maxWidth)
        .toDouble();
    final dialogHeight = screen.height - (2 * AppSpacing.s24);

    return Dialog(
      key: const Key('vehicle-details-dialog'),
      backgroundColor: AppColors.surface,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s24,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: dialogWidth,
          maxHeight: dialogHeight,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(context),
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.s24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildAlertRow(vehicle),
                      const SizedBox(height: AppSpacing.s16),
                      SectionCard(
                        title: 'Vehicle information',
                        icon: Icons.directions_car_rounded,
                        child: _InfoGrid(
                          tiles: [
                            InfoTile(
                              label: 'Vehicle Number',
                              value: vehicle.vehicleNumber,
                            ),
                            InfoTile(
                              label: 'Make & Model',
                              value: '${vehicle.brand} ${vehicle.model}',
                            ),
                            InfoTile(
                              label: 'Vehicle Type',
                              value: vehicle.vehicleType,
                            ),
                            InfoTile(
                              label: 'Company',
                              value: vehicle.company,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      _buildDriverSection(vehicle.driver),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.s16),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Done'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s24,
        AppSpacing.s24,
        AppSpacing.s16,
        AppSpacing.s24,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.headerGradientStart, AppColors.headerGradientEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.s12),
            decoration: BoxDecoration(
              color: AppColors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppRadius.input),
              border: Border.all(
                color: AppColors.white.withValues(alpha: 0.24),
              ),
            ),
            child: const Icon(
              Icons.directions_car_rounded,
              color: AppColors.white,
              size: AppSpacing.s24,
            ),
          ),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Vehicle Details',
                  style: AppTextStyles.h2.copyWith(color: AppColors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  vehicle.vehicleNumber,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.white.withValues(alpha: 0.82),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Close',
            color: AppColors.white,
          ),
        ],
      ),
    );
  }

  Widget _buildAlertRow(Vehicle vehicle) {
    return Wrap(
      spacing: AppSpacing.s8,
      runSpacing: AppSpacing.s8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StatusBadge(status: vehicle.status),
        if (vehicle.expiredDocumentCount > 0)
          _AlertPill(
            icon: Icons.warning_amber_rounded,
            label: '${vehicle.expiredDocumentCount} expired',
            background: AppColors.dangerTint,
            foreground: AppColors.danger,
          ),
        if (vehicle.expiringSoonDocumentCount > 0)
          _AlertPill(
            icon: Icons.access_time_rounded,
            label: '${vehicle.expiringSoonDocumentCount} expiring',
            background: AppColors.warningTint,
            foreground: AppColors.warning,
          ),
      ],
    );
  }

  Widget _buildDriverSection(DriverSummary? driver) {
    if (driver == null) {
      return SectionCard(
        title: 'Assigned driver',
        icon: Icons.person_outline_rounded,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.s16),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(AppRadius.input),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.person_off_outlined,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Text(
                  'No driver is assigned to this vehicle.',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final tiles = <InfoTile>[
      InfoTile(label: 'Full Name', value: driver.fullName),
      InfoTile(label: 'Phone', value: driver.phone ?? '—'),
      if (driver.email != null && driver.email!.isNotEmpty)
        InfoTile(label: 'Email', value: driver.email!),
      InfoTile(
        label: 'License Expiry Date',
        value: _formatDate(driver.licenseExpiryDate),
        trailing: driver.licenseExpiryStatus != null
            ? ExpiryBadge(status: driver.licenseExpiryStatus!)
            : null,
      ),
      InfoTile(
        label: 'Verification',
        value: driver.verificationStatus ?? '—',
        trailing: driver.verificationStatus != null
            ? VerificationBadge(status: driver.verificationStatus!)
            : null,
      ),
      if (driver.licenseNumber != null && driver.licenseNumber!.isNotEmpty)
        InfoTile(label: 'License Number', value: driver.licenseNumber!),
      if (driver.dateOfBirth != null)
        InfoTile(label: 'Date of Birth', value: _formatDate(driver.dateOfBirth)),
      if (driver.address != null && driver.address!.isNotEmpty)
        InfoTile(label: 'Address', value: driver.address!),
    ];

    return SectionCard(
      title: 'Assigned driver',
      icon: Icons.person_outline_rounded,
      helperText: driver.verificationStatus == 'VERIFIED'
          ? 'Verified and cleared for vehicle assignment.'
          : 'Driver profile details for this assignment.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DriverIdentity(driver: driver),
          const SizedBox(height: AppSpacing.s16),
          _InfoGrid(tiles: tiles),
        ],
      ),
    );
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '—';
    return DateFormat('d MMM yyyy').format(date);
  }
}

class _DriverIdentity extends StatelessWidget {
  final DriverSummary driver;

  const _DriverIdentity({required this.driver});

  @override
  Widget build(BuildContext context) {
    final identity = Row(
      children: [
        AppAvatar(
          name: driver.fullName,
          imageUrl: driver.profilePictureUrl,
          size: AvatarSize.medium,
        ),
        const SizedBox(width: AppSpacing.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                driver.fullName,
                style: AppTextStyles.labelLarge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                driver.phone ?? 'No phone number',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );

    final badge = driver.verificationStatus != null
        ? VerificationBadge(status: driver.verificationStatus!)
        : const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 420) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                identity,
                const SizedBox(height: AppSpacing.s12),
                badge,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: identity),
              const SizedBox(width: AppSpacing.s12),
              badge,
            ],
          );
        },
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
        if (constraints.maxWidth < 420) {
          return Column(
            children: [
              for (final tile in tiles) ...[
                tile,
                const SizedBox(height: AppSpacing.s12),
              ],
            ],
          );
        }

        return Wrap(
          spacing: AppSpacing.s12,
          runSpacing: AppSpacing.s12,
          children: [
            for (final tile in tiles)
              SizedBox(
                width: (constraints.maxWidth - AppSpacing.s12) / 2,
                child: tile,
              ),
          ],
        );
      },
    );
  }
}

class _AlertPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  const _AlertPill({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s8,
        vertical: AppSpacing.s4,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: AppSpacing.s16, color: foreground),
          const SizedBox(width: AppSpacing.s4),
          Text(
            label,
            style: AppTextStyles.label.copyWith(
              color: foreground,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
