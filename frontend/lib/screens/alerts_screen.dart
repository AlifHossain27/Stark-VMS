import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/vehicle_document.dart';
import '../providers/alerts_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';
import '../widgets/badges.dart';
import '../widgets/empty_state.dart';
import '../widgets/pager.dart';
import '../widgets/skeletons.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AlertsProvider>().fetchAlerts();
    });
  }

  Future<void> _openDocumentUrl(String url) async {
    try {
      final uri = Uri.parse(url);
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open document: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AlertsProvider>();
    final isDesktop = MediaQuery.of(context).size.width >= 700;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: AppEntrance(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Page Header
              Text('Document Alerts', style: AppTextStyles.h1),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Monitor expired compliance documents and upcoming renewal deadlines.',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              // Status Selector Tabs
              Container(
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.border)),
                ),
                child: Wrap(
                  spacing: AppSpacing.lg,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _buildTabButton(
                      label: 'Expired Documents',
                      status: 'EXPIRED',
                      icon: Icons.error_outline,
                      color: AppColors.danger,
                      isSelected: provider.status == 'EXPIRED',
                      onTap: () => provider.setStatus('EXPIRED'),
                    ),
                    _buildTabButton(
                      label: 'Expiring Soon',
                      status: 'EXPIRING_SOON',
                      icon: Icons.access_time,
                      color: AppColors.warning,
                      isSelected: provider.status == 'EXPIRING_SOON',
                      onTap: () => provider.setStatus('EXPIRING_SOON'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              // Error banner
              if (provider.errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.dangerTint,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.danger.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: AppColors.danger),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          provider.errorMessage!,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: () => provider.fetchAlerts(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Content: Skeleton, Empty, or Table/Card List
              if (provider.isLoading)
                const SkeletonTableRows(rows: 6)
              else if (provider.alerts.isEmpty)
                EmptyState(
                  icon: provider.status == 'EXPIRED'
                      ? Icons.verified_user_outlined
                      : Icons.thumb_up_alt_outlined,
                  title: provider.status == 'EXPIRED'
                      ? 'No expired documents!'
                      : 'No documents expiring soon!',
                  message: provider.status == 'EXPIRED'
                      ? 'All compliance certificates and registration papers are currently up to date.'
                      : 'There are no documents requiring renewal in the immediate 30-day window.',
                )
              else if (isDesktop)
                _buildDesktopTable(provider.alerts)
              else
                _buildMobileCardList(provider.alerts),

              const SizedBox(height: AppSpacing.xl),

              // Pager
              if (!provider.isLoading && provider.alertsPage.totalElements > 0)
                Pager(
                  page: provider.page,
                  size: provider.size,
                  totalElements: provider.alertsPage.totalElements,
                  totalPages: provider.alertsPage.totalPages,
                  first: provider.alertsPage.first,
                  last: provider.alertsPage.last,
                  onPageChanged: (newPage) => provider.setPage(newPage),
                  onSizeChanged: (newSize) => provider.setPageSize(newSize),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabButton({
    required String label,
    required String status,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isSelected ? color : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? color : AppColors.textSecondary,
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelLarge.copyWith(
                  color: isSelected ? color : AppColors.textSecondary,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopTable(List<VehicleDocument> documents) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 900),
          child: Table(
            columnWidths: const {
              0: FlexColumnWidth(2.5), // Document Name & Type
              1: FlexColumnWidth(2.0), // Vehicle
              2: FlexColumnWidth(2.0), // Expiration & Status
              3: FlexColumnWidth(1.2), // Size
              4: IntrinsicColumnWidth(), // Actions
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(bottom: BorderSide(color: AppColors.border)),
                ),
                children: [
                  _buildHeaderCell('DOCUMENT'),
                  _buildHeaderCell('VEHICLE'),
                  _buildHeaderCell('EXPIRY STATUS'),
                  _buildHeaderCell('FILE SIZE'),
                  _buildHeaderCell('ACTIONS', alignRight: true),
                ],
              ),
              for (final doc in documents)
                TableRow(
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: AppColors.border)),
                  ),
                  children: [
                    // Document Name & Type
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.md,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doc.name,
                            style: AppTextStyles.labelMedium.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            doc.documentType,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Vehicle Number & Link
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.md,
                      ),
                      child: InkWell(
                        onTap: () => context.go('/vehicles/${doc.vehicleId}'),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.directions_car,
                              size: 16,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(
                                doc.vehicleNumber.isNotEmpty
                                    ? doc.vehicleNumber
                                    : 'Vehicle #${doc.vehicleId}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.labelMedium.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Expiration & Status Badge
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.md,
                      ),
                      child: Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: ExpiryBadge(status: doc.expiryStatus),
                          ),
                          Text(
                            doc.expiryDate ?? 'No date',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySmall,
                          ),
                        ],
                      ),
                    ),

                    // File Size
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.md,
                      ),
                      child: Text(
                        doc.fileSizeFormatted,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),

                    // Actions
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.open_in_new, size: 18),
                            tooltip: 'View file',
                            onPressed: () => _openDocumentUrl(doc.fileUrl),
                          ),
                          IconButton(
                            icon: const Icon(Icons.arrow_forward, size: 18),
                            tooltip: 'Go to vehicle',
                            onPressed: () =>
                                context.go('/vehicles/${doc.vehicleId}'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCell(String label, {bool alignRight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Text(
        label,
        textAlign: alignRight ? TextAlign.right : TextAlign.left,
        style: AppTextStyles.labelSmall.copyWith(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildMobileCardList(List<VehicleDocument> documents) {
    return Column(
      children: [
        for (final doc in documents) ...[
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        doc.name,
                        style: AppTextStyles.labelLarge.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ExpiryBadge(status: doc.expiryStatus),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  doc.documentType,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    InkWell(
                      onTap: () => context.go('/vehicles/${doc.vehicleId}'),
                      child: Text(
                        doc.vehicleNumber.isNotEmpty
                            ? doc.vehicleNumber
                            : 'Vehicle #${doc.vehicleId}',
                        style: AppTextStyles.labelMedium.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      'Expires: ${doc.expiryDate ?? "—"}',
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: const Text('Open File'),
                      onPressed: () => _openDocumentUrl(doc.fileUrl),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.arrow_forward, size: 16),
                      label: const Text('Vehicle'),
                      onPressed: () => context.go('/vehicles/${doc.vehicleId}'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}
