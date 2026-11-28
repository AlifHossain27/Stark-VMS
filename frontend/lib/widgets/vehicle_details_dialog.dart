import 'package:flutter/material.dart';

import '../models/vehicle.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'badges.dart';
import 'info_tile.dart';

class VehicleDetailsDialog extends StatelessWidget {
  static const double maxWidth = 560;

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
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s24,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: dialogWidth,
          maxHeight: dialogHeight,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s24,
                AppSpacing.s16,
                AppSpacing.s16,
                AppSpacing.s16,
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.s8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryTint,
                      borderRadius: BorderRadius.circular(AppRadius.input),
                    ),
                    child: const Icon(
                      Icons.directions_car_rounded,
                      color: AppColors.primary,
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
                          style: AppTextStyles.h3,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: AppSpacing.s4),
                        Text(
                          vehicle.vehicleNumber,
                          style: AppTextStyles.label.copyWith(
                            fontWeight: FontWeight.w400,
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
                    style: IconButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      hoverColor: AppColors.neutralTint,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.s24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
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
                            label:
                                '${vehicle.expiringSoonDocumentCount} expiring',
                            background: AppColors.warningTint,
                            foreground: AppColors.warning,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final tiles = [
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
                          InfoTile(
                            label: 'Assigned Driver',
                            value: vehicle.driver?.fullName ?? 'Unassigned',
                          ),
                        ];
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
                                width:
                                    (constraints.maxWidth - AppSpacing.s12) / 2,
                                child: tile,
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: Wrap(
                alignment: WrapAlignment.end,
                children: [
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
