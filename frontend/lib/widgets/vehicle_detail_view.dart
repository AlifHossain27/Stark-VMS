import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../models/maintenance_record.dart';
import '../models/presign_response.dart';
import '../models/vehicle_document.dart';
import '../providers/auth_provider.dart';
import '../providers/vehicle_detail_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';
import '../widgets/app_avatar.dart';
import '../widgets/badges.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/info_tile.dart';
import '../widgets/kpi_tile.dart';
import '../widgets/pager.dart';
import '../widgets/section_card.dart';
import '../widgets/side_panel.dart';
import '../widgets/skeletons.dart';
import '../widgets/upload_field.dart';
import '../widgets/vehicle_form_dialog.dart';

class VehicleDetailView extends StatefulWidget {
  final int vehicleId;
  final bool readOnly;

  const VehicleDetailView({
    super.key,
    required this.vehicleId,
    this.readOnly = false,
  });

  @override
  State<VehicleDetailView> createState() => _VehicleDetailViewState();
}

class _VehicleDetailViewState extends State<VehicleDetailView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<VehicleDetailProvider>().loadAll(widget.vehicleId);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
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

  // Document SidePanel (Add / Edit)
  void _showDocumentSheet({VehicleDocument? doc}) {
    SidePanel.show(
      context: context,
      title: doc != null ? 'Edit Document' : 'Upload Document',
      builder: (ctx) => _DocumentFormSheet(
        vehicleId: widget.vehicleId,
        existingDocument: doc,
      ),
    );
  }

  // Maintenance SidePanel (Add / Edit)
  void _showMaintenanceSheet({MaintenanceRecord? record}) {
    SidePanel.show(
      context: context,
      title: record != null ? 'Edit Maintenance' : 'Log Maintenance Service',
      builder: (ctx) => _MaintenanceFormSheet(
        vehicleId: widget.vehicleId,
        existingRecord: record,
      ),
    );
  }

  Future<void> _handleDeleteDocument(VehicleDocument doc) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => ConfirmDialog(
        title: 'Delete Document',
        message:
            'Are you sure you want to delete "${doc.name}"? This file will be permanently removed.',
        confirmLabel: 'Delete Document',
        destructive: true,
      ),
    );

    if (confirmed == true && mounted) {
      final success = await context
          .read<VehicleDetailProvider>()
          .deleteDocument(widget.vehicleId, doc.id);
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Document deleted successfully'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  Future<void> _handleDeleteMaintenance(MaintenanceRecord rec) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => ConfirmDialog(
        title: 'Delete Maintenance Record',
        message:
            'Are you sure you want to delete the ${rec.maintenanceType} record from ${rec.serviceDate}?',
        confirmLabel: 'Delete Record',
        destructive: true,
      ),
    );

    if (confirmed == true && mounted) {
      final success = await context
          .read<VehicleDetailProvider>()
          .deleteMaintenance(widget.vehicleId, rec.id);
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Maintenance record deleted successfully'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VehicleDetailProvider>();
    final auth = context.watch<AuthProvider>();
    final isAdmin = auth.isAdmin && !widget.readOnly;

    if (provider.isLoadingVehicle && provider.vehicle == null) {
      return const Center(child: SkeletonCard(height: 400));
    }

    if (provider.vehicleError != null && provider.vehicle == null) {
      return Center(
        child: EmptyState(
          icon: Icons.error_outline,
          title: 'Failed to load vehicle',
          message: provider.vehicleError!,
          actionLabel: 'Retry',
          onAction: () => provider.loadAll(widget.vehicleId),
        ),
      );
    }

    final vehicle = provider.vehicle;
    if (vehicle == null) return const SizedBox.shrink();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: AppEntrance(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Back Button & Actions Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/vehicles');
                      }
                    },
                    tooltip: 'Back',
                  ),
                  if (isAdmin)
                    ElevatedButton.icon(
                      onPressed: () async {
                        final detailProvider =
                            context.read<VehicleDetailProvider>();
                        final saved = await VehicleFormDialog.show(
                          context,
                          vehicle,
                        );
                        if (saved == true) {
                          await detailProvider.loadAll(widget.vehicleId);
                        }
                      },
                      icon: const Icon(Icons.edit, size: 16),
                      label: const Text('Edit Vehicle'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.cardBackground,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                          vertical: AppSpacing.md,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Gradient Header Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.xxl),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.headerGradientStart, AppColors.headerGradientEnd],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.headerGradientStart.withValues(alpha: 0.2),
                      offset: const Offset(0, 4),
                      blurRadius: 16,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final compact = constraints.maxWidth < 700;
                        final identity = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: AppSpacing.md,
                              runSpacing: AppSpacing.sm,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  vehicle.vehicleNumber,
                                  style: AppTextStyles.h1.copyWith(
                                    color: AppColors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                StatusBadge(status: vehicle.status),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              '${vehicle.brand} ${vehicle.model} • ${vehicle.vehicleType} • ${vehicle.company}',
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: AppColors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        );
                        final driverCard = vehicle.driver != null
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: AppSpacing.sm,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.white.withValues(alpha: 0.15),
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.input),
                                  border: Border.all(
                                    color: AppColors.white
                                        .withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AppAvatar(
                                      name: vehicle.driver!.fullName,
                                      imageUrl:
                                          vehicle.driver!.profilePictureUrl,
                                      size: 32,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Flexible(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            vehicle.driver!.fullName,
                                            style: AppTextStyles.labelMedium
                                                .copyWith(
                                              color: AppColors.white,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            vehicle.driver!.phone ?? '—',
                                            style: AppTextStyles.bodySmall
                                                .copyWith(
                                              color: AppColors.white
                                                  .withValues(alpha: 0.75),
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: AppSpacing.sm,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.white.withValues(alpha: 0.15),
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.input),
                                ),
                                child: Text(
                                  'Unassigned Driver',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color:
                                        AppColors.white.withValues(alpha: 0.8),
                                  ),
                                ),
                              );
                        if (compact) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              identity,
                              const SizedBox(height: AppSpacing.md),
                              driverCard,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: identity),
                            const SizedBox(width: AppSpacing.md),
                            Flexible(child: driverCard),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              // Tab Bar
              Container(
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.border)),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isScrollable = constraints.maxWidth < 600;
                    return TabBar(
                      controller: _tabController,
                      isScrollable: isScrollable,
                      tabAlignment:
                          isScrollable ? TabAlignment.start : TabAlignment.fill,
                      labelColor: AppColors.primary,
                      unselectedLabelColor: AppColors.textSecondary,
                      indicatorColor: AppColors.primary,
                      indicatorWeight: 3,
                      labelStyle: AppTextStyles.labelLarge,
                      tabs: [
                        const Tab(text: 'Overview'),
                        Tab(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Documents'),
                              if (provider.documents.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Text(
                                    '${provider.documents.length}',
                                    style: TextStyle(
                                      fontSize: AppTextStyles.label.fontSize,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Tab(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Maintenance'),
                              if (provider.maintenanceSummary != null &&
                                  provider.maintenanceSummary!.recordCount >
                                      0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Text(
                                    '${provider.maintenanceSummary!.recordCount}',
                                    style: TextStyle(
                                      fontSize: AppTextStyles.label.fontSize,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              // Tab View Content
              AnimatedBuilder(
                animation: _tabController,
                builder: (context, _) {
                  switch (_tabController.index) {
                    case 0:
                      return _buildOverviewTab(vehicle, isAdmin);
                    case 1:
                      return _buildDocumentsTab(provider, isAdmin);
                    case 2:
                      return _buildMaintenanceTab(provider, isAdmin);
                    default:
                      return const SizedBox.shrink();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 1: OVERVIEW
  // ---------------------------------------------------------------------------
  Widget _buildOverviewTab(dynamic vehicle, bool isAdmin) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Specs & Details Grid
        SectionCard(
          title: 'Vehicle Specifications',
          helperText: 'Core identifiers and operational status.',
          child: Wrap(
            spacing: AppSpacing.xxl,
            runSpacing: AppSpacing.lg,
            children: [
              InfoTile(label: 'Registration Number', value: vehicle.vehicleNumber),
              InfoTile(label: 'Brand / Make', value: vehicle.brand),
              InfoTile(label: 'Model', value: vehicle.model),
              InfoTile(label: 'Body / Type', value: vehicle.vehicleType),
              InfoTile(label: 'Operating Company', value: vehicle.company),
              InfoTile(label: 'Fleet Status', value: vehicle.status),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),

        // Assigned Driver Card
        SectionCard(
          title: 'Assigned Driver',
          helperText: 'Authorized driver currently assigned to this vehicle.',
          child: vehicle.driver != null
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppAvatar(
                      name: vehicle.driver!.fullName,
                      imageUrl: vehicle.driver!.profilePictureUrl,
                      size: 54,
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                vehicle.driver!.fullName,
                                style: AppTextStyles.labelLarge.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (isAdmin)
                                InkWell(
                                  onTap: () => context
                                      .go('/drivers/${vehicle.driver!.id}'),
                                  child: const Text(
                                    'View Profile →',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Phone: ${vehicle.driver!.phone ?? "—"}',
                            style: AppTextStyles.bodyMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : const Text(
                  'No driver assigned to this vehicle.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 2: DOCUMENTS
  // ---------------------------------------------------------------------------
  Widget _buildDocumentsTab(VehicleDetailProvider provider, bool isAdmin) {
    if (provider.isLoadingDocuments && provider.documents.isEmpty) {
      return const SkeletonCard(height: 200);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Toolbar
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Vehicle Documents', style: AppTextStyles.h2),
            if (isAdmin)
              ElevatedButton.icon(
                onPressed: () => _showDocumentSheet(),
                icon: const Icon(Icons.upload_file, size: 16),
                label: const Text('Upload Document'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.cardBackground,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        if (provider.documents.isEmpty)
          EmptyState(
            icon: Icons.folder_open_outlined,
            title: 'No documents attached',
            message:
                'Registration papers, insurance certificates, and tax tokens can be stored here.',
            actionLabel: isAdmin ? 'Upload Document' : null,
            onAction: isAdmin ? () => _showDocumentSheet() : null,
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 380,
              mainAxisExtent: 220,
              crossAxisSpacing: AppSpacing.lg,
              mainAxisSpacing: AppSpacing.lg,
            ),
            itemCount: provider.documents.length,
            itemBuilder: (context, index) {
              final doc = provider.documents[index];
              return _buildDocumentCard(doc, isAdmin);
            },
          ),
      ],
    );
  }

  Widget _buildDocumentCard(VehicleDocument doc, bool isAdmin) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.primaryTint,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.description,
                    color: AppColors.primary, size: 24),
              ),
              ExpiryBadge(status: doc.expiryStatus),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            doc.name,
            style: AppTextStyles.labelLarge.copyWith(fontWeight: FontWeight.bold),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            doc.documentType,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            doc.expiryDate != null
                ? 'Expires: ${doc.expiryDate}'
                : 'No expiration date',
            style: AppTextStyles.bodySmall.copyWith(
              color: doc.expiryStatus == 'EXPIRED'
                  ? AppColors.danger
                  : (doc.expiryStatus == 'EXPIRING_SOON'
                      ? AppColors.warning
                      : AppColors.textSecondary),
            ),
          ),
          const Spacer(),
          const Divider(color: AppColors.border),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                doc.fileSizeFormatted,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.open_in_new, size: 18),
                    tooltip: 'Open in new tab',
                    onPressed: () => _openDocumentUrl(doc.fileUrl),
                  ),
                  if (isAdmin) ...[
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      tooltip: 'Edit document',
                      onPressed: () => _showDocumentSheet(doc: doc),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          size: 18, color: AppColors.danger),
                      tooltip: 'Delete document',
                      onPressed: () => _handleDeleteDocument(doc),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 3: MAINTENANCE
  // ---------------------------------------------------------------------------
  Widget _buildMaintenanceTab(VehicleDetailProvider provider, bool isAdmin) {
    final summary = provider.maintenanceSummary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // KPI Summary Cards
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final columns = width < 600 ? 1 : (width < 900 ? 2 : 3);
            final tiles = [
              KpiTile(
                title: 'Total Services',
                value: summary?.recordCount.toString() ?? '0',
                icon: Icons.build_circle_outlined,
              ),
              KpiTile(
                title: 'Total Maintenance Cost',
                value: summary != null
                    ? '${AppConfig.currency} ${summary.totalCost.toStringAsFixed(2)}'
                    : '${AppConfig.currency} 0.00',
                icon: Icons.payments_outlined,
              ),
              KpiTile(
                title: 'Last Service Date',
                value: summary?.lastServiceDate ?? 'Never',
                icon: Icons.calendar_month_outlined,
              ),
            ];

            if (columns == 1) {
              return Column(
                children: [
                  for (int i = 0; i < tiles.length; i++) ...[
                    tiles[i],
                    if (i < tiles.length - 1)
                      const SizedBox(height: AppSpacing.lg),
                  ],
                ],
              );
            }

            return Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.lg,
              children: [
                for (final tile in tiles)
                  SizedBox(
                    width: (width - (AppSpacing.lg * (columns - 1))) / columns,
                    child: tile,
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.xl),

        // History Header & Action
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Maintenance History', style: AppTextStyles.h2),
            if (isAdmin)
              ElevatedButton.icon(
                onPressed: () => _showMaintenanceSheet(),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Log Service'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.cardBackground,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // Maintenance Table or Empty State
        if (provider.isLoadingMaintenance && provider.maintenanceRecords.isEmpty)
          const SkeletonTableRows(rows: 5)
        else if (provider.maintenanceRecords.isEmpty)
          EmptyState(
            icon: Icons.car_repair_outlined,
            title: 'No maintenance records found',
            message:
                'Regular service, oil changes, tire rotations and repairs will appear here.',
            actionLabel: isAdmin ? 'Log First Service' : null,
            onAction: isAdmin ? () => _showMaintenanceSheet() : null,
          )
        else ...[
          LayoutBuilder(
            builder: (context, constraints) {
              final table = Container(
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Table(
                  columnWidths: const {
                    0: FlexColumnWidth(1.6), // Date
                    1: FlexColumnWidth(1.8), // Type
                    2: FlexColumnWidth(1.6), // Cost
                    3: FlexColumnWidth(2.0), // Workshop
                    4: FlexColumnWidth(2.5), // Notes
                    5: IntrinsicColumnWidth(), // Actions
                  },
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    TableRow(
                      decoration: const BoxDecoration(
                        color: AppColors.surface,
                        border:
                            Border(bottom: BorderSide(color: AppColors.border)),
                      ),
                      children: [
                        _buildHeaderCell('DATE'),
                        _buildHeaderCell('TYPE'),
                        _buildHeaderCell('COST'),
                        _buildHeaderCell('WORKSHOP'),
                        _buildHeaderCell('NOTES'),
                        _buildHeaderCell('ACTIONS', alignRight: true),
                      ],
                    ),
                    for (final rec in provider.maintenanceRecords)
                      TableRow(
                        decoration: const BoxDecoration(
                          border: Border(
                              bottom: BorderSide(color: AppColors.border)),
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Text(rec.serviceDate,
                                style: AppTextStyles.labelMedium),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Text(rec.maintenanceType,
                                style: AppTextStyles.bodyMedium),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Text(
                              '${AppConfig.currency} ${rec.cost.toStringAsFixed(2)}',
                              style: AppTextStyles.labelMedium.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Text(rec.workshop,
                                style: AppTextStyles.bodyMedium),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Text(
                              rec.notes ?? '—',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (isAdmin) ...[
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined,
                                        size: 18),
                                    onPressed: () =>
                                        _showMaintenanceSheet(record: rec),
                                    tooltip: 'Edit record',
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        size: 18, color: AppColors.danger),
                                    onPressed: () =>
                                        _handleDeleteMaintenance(rec),
                                    tooltip: 'Delete record',
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              );

              if (constraints.maxWidth < 900) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 900),
                    child: table,
                  ),
                );
              }
              return table;
            },
          ),
          const SizedBox(height: AppSpacing.lg),

          // Pager
          Pager(
            page: provider.maintenancePageNum,
            size: provider.maintenancePageSize,
            totalElements: provider.maintenancePage.totalElements,
            totalPages: provider.maintenancePage.totalPages,
            first: provider.maintenancePage.first,
            last: provider.maintenancePage.last,
            onPageChanged: (newPage) =>
                provider.setMaintenancePage(newPage),
            onSizeChanged: (newSize) =>
                provider.setMaintenancePageSize(newSize),
          ),
        ],
      ],
    );
  }

  Widget _buildHeaderCell(String label, {bool alignRight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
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
}

// -----------------------------------------------------------------------------
// DOCUMENT FORM SHEET
// -----------------------------------------------------------------------------
class _DocumentFormSheet extends StatefulWidget {
  final int vehicleId;
  final VehicleDocument? existingDocument;

  const _DocumentFormSheet({
    required this.vehicleId,
    this.existingDocument,
  });

  bool get isEditing => existingDocument != null;

  @override
  State<_DocumentFormSheet> createState() => _DocumentFormSheetState();
}

class _DocumentFormSheetState extends State<_DocumentFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _expiryDateController = TextEditingController();

  String _selectedType = 'REGISTRATION';
  String? _uploadId;
  bool _isSaving = false;

  static const List<String> _types = [
    'REGISTRATION',
    'INSURANCE',
    'FITNESS_CERTIFICATE',
    'TAX_TOKEN',
    'ROUTE_PERMIT',
    'POLLUTION_UNDER_CONTROL',
    'OTHER',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.isEditing) {
      _nameController.text = widget.existingDocument!.name;
      _expiryDateController.text = widget.existingDocument!.expiryDate ?? '';
      _selectedType = widget.existingDocument!.documentType;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _expiryDateController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    if (!widget.isEditing && (_uploadId == null || _uploadId!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload a document file (PDF or image).'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    final provider = context.read<VehicleDetailProvider>();

    bool success;
    if (widget.isEditing) {
      success = await provider.updateDocument(
        vehicleId: widget.vehicleId,
        documentId: widget.existingDocument!.id,
        documentType: _selectedType,
        name: _nameController.text.trim(),
        expiryDate: _expiryDateController.text.trim(),
        uploadId: _uploadId,
      );
    } else {
      success = await provider.addDocument(
        vehicleId: widget.vehicleId,
        documentType: _selectedType,
        name: _nameController.text.trim(),
        expiryDate: _expiryDateController.text.trim(),
        uploadId: _uploadId!,
      );
    }

    if (mounted) {
      setState(() => _isSaving = false);
      if (success) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.isEditing
                ? 'Document updated successfully'
                : 'Document uploaded successfully'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Upload field
            UploadField(
              label: 'Document File (PDF or Image, max 10MB) *',
              purpose: UploadPurpose.vehicleDocument,
              initialFileUrl: widget.existingDocument?.fileUrl,
              onUploadSuccess: (uploadId, _) {
                setState(() => _uploadId = uploadId);
              },
              onRemove: () {
                setState(() => _uploadId = null);
              },
            ),
            const SizedBox(height: AppSpacing.lg),

            // Document Type Dropdown
            Text('Document Category *', style: AppTextStyles.labelMedium),
            const SizedBox(height: AppSpacing.xs),
            DropdownButtonFormField<String>(
              initialValue: _selectedType,
              items: _types
                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedType = v);
              },
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Document Name
            Text('Document Title *', style: AppTextStyles.labelMedium),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              controller: _nameController,
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Title is required';
                return null;
              },
              decoration: InputDecoration(
                hintText: 'e.g. 2026 Insurance Policy',
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Expiry Date
            Text('Expiration Date (Optional)', style: AppTextStyles.labelMedium),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              controller: _expiryDateController,
              readOnly: true,
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: DateTime.now().add(const Duration(days: 365)),
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2050),
                );
                if (picked != null) {
                  _expiryDateController.text =
                      DateFormat('yyyy-MM-dd').format(picked);
                }
              },
              decoration: InputDecoration(
                hintText: 'YYYY-MM-DD',
                suffixIcon: _expiryDateController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () => _expiryDateController.clear(),
                      )
                    : const Icon(Icons.calendar_today, size: 18),
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _handleSave,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.cardBackground,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.cardBackground,
                        ),
                      )
                    : Text(
                        widget.isEditing ? 'Save Changes' : 'Upload Document',
                        style: AppTextStyles.labelLarge.copyWith(
                          color: AppColors.cardBackground,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// MAINTENANCE FORM SHEET
// -----------------------------------------------------------------------------
class _MaintenanceFormSheet extends StatefulWidget {
  final int vehicleId;
  final MaintenanceRecord? existingRecord;

  const _MaintenanceFormSheet({
    required this.vehicleId,
    this.existingRecord,
  });

  bool get isEditing => existingRecord != null;

  @override
  State<_MaintenanceFormSheet> createState() => _MaintenanceFormSheetState();
}

class _MaintenanceFormSheetState extends State<_MaintenanceFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _serviceDateController = TextEditingController();
  final _costController = TextEditingController();
  final _workshopController = TextEditingController();
  final _notesController = TextEditingController();

  String _selectedType = 'SCHEDULED_SERVICE';
  bool _isSaving = false;

  static const List<String> _types = [
    'SCHEDULED_SERVICE',
    'OIL_CHANGE',
    'TIRE_REPLACEMENT',
    'BRAKE_SERVICE',
    'BATTERY_REPLACEMENT',
    'ENGINE_REPAIR',
    'TRANSMISSION_REPAIR',
    'ELECTRICAL_REPAIR',
    'BODY_WORK',
    'INSPECTION',
    'OTHER',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.isEditing) {
      final r = widget.existingRecord!;
      _selectedType = r.maintenanceType;
      _serviceDateController.text = r.serviceDate;
      _costController.text = r.cost.toStringAsFixed(2);
      _workshopController.text = r.workshop;
      _notesController.text = r.notes ?? '';
    } else {
      _serviceDateController.text =
          DateFormat('yyyy-MM-dd').format(DateTime.now());
    }
  }

  @override
  void dispose() {
    _serviceDateController.dispose();
    _costController.dispose();
    _workshopController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    final costVal = double.tryParse(_costController.text.trim());
    if (costVal == null || costVal < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid cost (0 or greater).'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    final provider = context.read<VehicleDetailProvider>();

    bool success;
    if (widget.isEditing) {
      success = await provider.updateMaintenance(
        vehicleId: widget.vehicleId,
        recordId: widget.existingRecord!.id,
        maintenanceType: _selectedType,
        serviceDate: _serviceDateController.text.trim(),
        cost: costVal,
        workshop: _workshopController.text.trim(),
        notes: _notesController.text.trim(),
      );
    } else {
      success = await provider.addMaintenance(
        vehicleId: widget.vehicleId,
        maintenanceType: _selectedType,
        serviceDate: _serviceDateController.text.trim(),
        cost: costVal,
        workshop: _workshopController.text.trim(),
        notes: _notesController.text.trim(),
      );
    }

    if (mounted) {
      setState(() => _isSaving = false);
      if (success) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.isEditing
                ? 'Maintenance record updated'
                : 'Service logged successfully'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Service Type
            Text('Maintenance Type *', style: AppTextStyles.labelMedium),
            const SizedBox(height: AppSpacing.xs),
            DropdownButtonFormField<String>(
              initialValue: _selectedType,
              items: _types
                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedType = v);
              },
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Service Date (cannot be in the future per contract)
            Text('Service Date *', style: AppTextStyles.labelMedium),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              controller: _serviceDateController,
              readOnly: true,
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Date is required';
                return null;
              },
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: DateTime.now(),
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now(),
                );
                if (picked != null) {
                  _serviceDateController.text =
                      DateFormat('yyyy-MM-dd').format(picked);
                }
              },
              decoration: InputDecoration(
                hintText: 'YYYY-MM-DD',
                suffixIcon: const Icon(Icons.calendar_today, size: 18),
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Cost
            Text('Cost (${AppConfig.currency}) *',
                style: AppTextStyles.labelMedium),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              controller: _costController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Cost is required';
                final n = double.tryParse(v.trim());
                if (n == null || n < 0) return 'Must be a positive number';
                final parts = v.trim().split('.');
                if (parts.length > 1 && parts[1].length > 2) {
                  return 'At most 2 decimal places allowed';
                }
                return null;
              },
              decoration: InputDecoration(
                hintText: '0.00',
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Workshop
            Text('Workshop / Service Center *',
                style: AppTextStyles.labelMedium),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              controller: _workshopController,
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Workshop is required';
                if (v.trim().length > 100) return 'Max 100 characters';
                return null;
              },
              decoration: InputDecoration(
                hintText: 'e.g. Navana Toyota Service Center',
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Notes
            Text('Notes & Remarks (Optional)',
                style: AppTextStyles.labelMedium),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              controller: _notesController,
              maxLines: 3,
              validator: (v) {
                if (v != null && v.trim().length > 1000) {
                  return 'Max 1000 characters';
                }
                return null;
              },
              decoration: InputDecoration(
                hintText: 'Describe service, parts replaced, recommendations...',
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _handleSave,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.cardBackground,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.cardBackground,
                        ),
                      )
                    : Text(
                        widget.isEditing ? 'Save Changes' : 'Log Service Record',
                        style: AppTextStyles.labelLarge.copyWith(
                          color: AppColors.cardBackground,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
