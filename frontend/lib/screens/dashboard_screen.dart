import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../models/dashboard_summary.dart';
import '../providers/auth_provider.dart';
import '../providers/dashboard_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';
import '../widgets/badges.dart';
import '../widgets/kpi_tile.dart';
import '../widgets/section_card.dart';
import '../widgets/app_shell.dart';
import '../widgets/skeletons.dart';
import '../widgets/vehicle_form_dialog.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DashboardProvider>().loadDashboard();
    });
  }

  @override
  Widget build(BuildContext context) {
    final dashboardProvider = context.watch<DashboardProvider>();
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.user;
    final isAdmin = authProvider.isAdmin;

    final summary = dashboardProvider.summary;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        controller: ShellScrollController.maybeOf(context),
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: AppEntrance(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Welcome Strip
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.xl),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      offset: const Offset(0, 2),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isCompact = constraints.maxWidth < 700;
                    final adminAction = isAdmin
                        ? ElevatedButton.icon(
                            key: const Key('dashboard-register-vehicle-button'),
                            onPressed: () => VehicleFormDialog.show(context),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Register Vehicle'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.cardBackground,
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.lg,
                                vertical: AppSpacing.md,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.input,
                                ),
                              ),
                            ),
                          )
                        : null;
                    final welcomeContent = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.sm,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Welcome back, ${user?.fullName ?? "Fleet Manager"}',
                              style: AppTextStyles.h1,
                            ),
                            if (user?.role != null) RoleBadge(role: user!.role),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Operations overview and Stark Group fleet metrics for ${DateFormat.yMMMMd().format(DateTime.now())}.',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          softWrap: true,
                        ),
                      ],
                    );

                    if (!isAdmin) return welcomeContent;
                    if (isCompact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          welcomeContent,
                          const SizedBox(height: AppSpacing.lg),
                          adminAction!,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(child: welcomeContent),
                        const SizedBox(width: AppSpacing.lg),
                        adminAction!,
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),

              // Error banner
              if (dashboardProvider.errorMessage != null) ...[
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
                          dashboardProvider.errorMessage!,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: () => dashboardProvider.loadDashboard(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Loading skeleton or content
              if (dashboardProvider.isLoading && summary == null) ...[
                const SkeletonKpiGrid(count: 4),
                const SizedBox(height: AppSpacing.xl),
                const SkeletonCard(height: 300),
              ] else if (summary != null) ...[
                // Section 1: KPI Grid
                _buildKpiSection(summary, isAdmin),
                const SizedBox(height: AppSpacing.xxl),

                // Section 2: 6-Month Maintenance Spend Bar Chart
                _buildMaintenanceChart(summary.maintenance.monthly),
                const SizedBox(height: AppSpacing.xxl),

                // Section 3: Recent Activity Split (Recent Maintenance + Expiring Docs)
                _buildRecentActivitySplit(summary),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKpiSection(DashboardSummary summary, bool isAdmin) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Vehicles KPI Row
        Text('Fleet Readiness', style: AppTextStyles.h2),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 900;
            return GridView.count(
              crossAxisCount: isWide ? 4 : 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: AppSpacing.lg,
              mainAxisSpacing: AppSpacing.lg,
              mainAxisExtent: isWide ? 148 : 160,
              children: [
                KpiTile(
                  title: 'Total Vehicles',
                  value: summary.vehicles.total.toString(),
                  icon: Icons.directions_car_outlined,
                  onTap: () => context.go('/vehicles'),
                ),
                KpiTile(
                  title: 'Active Fleet',
                  value: summary.vehicles.active.toString(),
                  icon: Icons.check_circle_outline,
                  color: AppColors.success,
                  onTap: () => context.go('/vehicles'),
                ),
                KpiTile(
                  title: 'In Maintenance',
                  value: summary.vehicles.maintenance.toString(),
                  icon: Icons.build_outlined,
                  color: AppColors.warning,
                  onTap: () => context.go('/vehicles'),
                ),
                KpiTile(
                  title: 'Inactive',
                  value: summary.vehicles.inactive.toString(),
                  icon: Icons.pause_circle_outline,
                  color: AppColors.textTertiary,
                  onTap: () => context.go('/vehicles'),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.xl),

        // Compliance & Drivers KPI Row
        Text('Compliance & Drivers', style: AppTextStyles.h2),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 900;
            return GridView.count(
              crossAxisCount: isWide ? 4 : 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: AppSpacing.lg,
              mainAxisSpacing: AppSpacing.lg,
              mainAxisExtent: isWide ? 148 : 160,
              children: [
                KpiTile(
                  title: 'Expired Documents',
                  value: summary.documents.expired.toString(),
                  icon: Icons.warning_amber_rounded,
                  color: AppColors.danger,
                  onTap: () => context.go('/alerts'),
                ),
                KpiTile(
                  title: 'Expiring Soon (30d)',
                  value: summary.documents.expiringSoon.toString(),
                  icon: Icons.access_time,
                  color: AppColors.warning,
                  onTap: () => context.go('/alerts'),
                ),
                if (isAdmin) ...[
                  KpiTile(
                    title: 'Pending Driver Reviews',
                    value: summary.drivers.pending.toString(),
                    icon: Icons.person_search_outlined,
                    color: summary.drivers.pending > 0
                        ? AppColors.primary
                        : AppColors.textSecondary,
                    onTap: () => context.go('/drivers'),
                  ),
                  KpiTile(
                    title: 'Available Drivers',
                    value: summary.drivers.available.toString(),
                    icon: Icons.badge_outlined,
                    color: AppColors.success,
                    onTap: () => context.go('/drivers'),
                  ),
                ] else ...[
                  KpiTile(
                    title: 'Valid Documents',
                    value: summary.documents.valid.toString(),
                    icon: Icons.verified_outlined,
                    color: AppColors.success,
                  ),
                  KpiTile(
                    title: 'This Month Spend',
                    value:
                        '${AppConfig.currency} ${summary.maintenance.costThisMonth.toStringAsFixed(0)}',
                    icon: Icons.payments_outlined,
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 6-MONTH MAINTENANCE BAR CHART (Composed with standard Flutter widgets)
  // ---------------------------------------------------------------------------
  Widget _buildMaintenanceChart(List<MonthlyMaintenance> monthly) {
    if (monthly.isEmpty) return const SizedBox.shrink();

    // Find maximum cost for relative scaling
    final maxCost = monthly
        .map((m) => m.totalCost)
        .fold<double>(0.0, (prev, cost) => math.max(prev, cost));
    final effectiveMax = maxCost > 0 ? maxCost : 100.0;

    return SectionCard(
      title: 'Maintenance Expenditure (Last 6 Months)',
      helperText:
          'Monthly service expense trends across all fleet vehicles (${AppConfig.currency}).',
      child: Column(
        children: [
          const SizedBox(height: AppSpacing.lg),
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 600;
              final barRow = Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: isNarrow ? MainAxisSize.min : MainAxisSize.max,
                mainAxisAlignment: isNarrow
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.spaceEvenly,
                children: [
                  for (final item in monthly)
                    _buildChartBar(
                      item: item,
                      heightRatio: item.totalCost / effectiveMax,
                      barWidth: AppSpacing.xxl,
                    ),
                ],
              );
              return SizedBox(
                height: 200,
                child: isNarrow
                    ? SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: barRow,
                      )
                    : barRow,
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }

  Widget _buildChartBar({
    required MonthlyMaintenance item,
    required double heightRatio,
    required double barWidth,
  }) {
    final clampedRatio = heightRatio.clamp(0.04, 1.0); // minimum visible height
    final barHeight = 150.0 * clampedRatio;

    return Tooltip(
      message:
          '${item.month}\nCost: ${AppConfig.currency} ${item.totalCost.toStringAsFixed(2)}\nServices: ${item.recordCount}',
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      textStyle: AppTextStyles.bodySmall.copyWith(
        color: AppColors.cardBackground,
      ),
      child: SizedBox(
        width: barWidth,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              '${AppConfig.currency} ${(item.totalCost / 1000).toStringAsFixed(1)}k',
              style: AppTextStyles.micro.copyWith(fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.xs),
            Container(
              width: double.infinity,
              height: barHeight,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    AppColors.headerGradientEnd,
                    AppColors.headerGradientStart,
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.input),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    offset: const Offset(0, 2),
                    blurRadius: 4,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              item.month,
              style: AppTextStyles.labelSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // RECENT ACTIVITY SPLIT
  // ---------------------------------------------------------------------------
  Widget _buildRecentActivitySplit(DashboardSummary summary) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        final recentMaintenanceCard = SectionCard(
          title: 'Recent Maintenance Logs',
          helperText:
              'Latest service and repair records entered into the system.',
          child: summary.recentMaintenance.isEmpty
              ? const Text(
                  'No maintenance services logged yet.',
                  style: TextStyle(color: AppColors.textSecondary),
                )
              : Column(
                  children: [
                    for (final rec in summary.recentMaintenance) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.sm,
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.xs),
                              decoration: BoxDecoration(
                                color: AppColors.primaryTint,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Icon(
                                Icons.build,
                                size: 16,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    rec.vehicleNumber,
                                    style: AppTextStyles.labelMedium.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '${rec.maintenanceType} • ${rec.workshop}',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${AppConfig.currency} ${rec.cost.toStringAsFixed(2)}',
                                  style: AppTextStyles.labelMedium.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  rec.serviceDate,
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textTertiary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Divider(color: AppColors.border),
                    ],
                  ],
                ),
        );

        final expiringDocsCard = SectionCard(
          title: 'Critical Document Expiries',
          helperText:
              'Upcoming renewal deadlines requiring immediate attention.',
          child: summary.expiringDocuments.isEmpty
              ? const Text(
                  'No documents are currently expired or expiring soon.',
                  style: TextStyle(color: AppColors.textSecondary),
                )
              : Column(
                  children: [
                    for (final doc in summary.expiringDocuments) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.sm,
                        ),
                        child: Row(
                          children: [
                            ExpiryBadge(status: doc.expiryStatus),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    doc.name,
                                    style: AppTextStyles.labelMedium.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${doc.vehicleNumber.isNotEmpty ? doc.vehicleNumber : "Vehicle"} • ${doc.documentType}',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              doc.expiryDate ?? '—',
                              style: AppTextStyles.bodySmall.copyWith(
                                fontWeight: FontWeight.bold,
                                color: doc.expiryStatus == 'EXPIRED'
                                    ? AppColors.danger
                                    : AppColors.warning,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(color: AppColors.border),
                    ],
                  ],
                ),
        );

        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: recentMaintenanceCard),
              const SizedBox(width: AppSpacing.xl),
              Expanded(child: expiringDocsCard),
            ],
          );
        } else {
          return Column(
            children: [
              recentMaintenanceCard,
              const SizedBox(height: AppSpacing.xl),
              expiringDocsCard,
            ],
          );
        }
      },
    );
  }
}
