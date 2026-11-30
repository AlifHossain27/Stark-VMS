import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../models/driver_summary.dart';
import '../models/maintenance_record.dart';
import '../models/presign_response.dart';
import '../models/vehicle.dart';
import '../models/vehicle_document.dart';
import '../providers/auth_provider.dart';
import '../providers/vehicle_detail_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';
import '../widgets/app_avatar.dart';
import '../widgets/app_shell.dart';
import '../widgets/app_toast.dart';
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

class VehicleDetailView extends StatefulWidget {
  final int vehicleId;
  final bool readOnly;
  final bool allowMaintenanceWrite;

  const VehicleDetailView({
    super.key,
    required this.vehicleId,
    this.readOnly = false,
    this.allowMaintenanceWrite = false,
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
      final provider = context.read<VehicleDetailProvider>();
      // USER may only see the overview, so do not fetch the locked sections.
      if (context.read<AuthProvider>().isUser) {
        provider.loadVehicle(widget.vehicleId);
      } else {
        provider.loadAll(widget.vehicleId);
      }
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
        AppToast.error(
          context,
          'Could not open document: $e',
          title: 'Document unavailable',
        );
      }
    }
  }

  // Document SidePanel (Add / Edit)
  void _showDocumentSheet({VehicleDocument? doc}) {
    // The panel is rendered in the root Navigator overlay, so route-level
    // providers are not inherited. Pass the provider instance through.
    final provider = context.read<VehicleDetailProvider>();
    SidePanel.show(
      context: context,
      title: doc != null ? 'Edit Document' : 'Upload Document',
      builder: (ctx) => _DocumentFormSheet(
        vehicleId: widget.vehicleId,
        existingDocument: doc,
        provider: provider,
      ),
    );
  }

  // Maintenance SidePanel (Add / Edit)
  void _showMaintenanceSheet({MaintenanceRecord? record}) {
    // The panel is rendered in the root Navigator overlay, so route-level
    // providers are not inherited. Pass the provider instance through.
    final provider = context.read<VehicleDetailProvider>();
    SidePanel.show(
      context: context,
      title: record != null ? 'Edit Maintenance' : 'Log Maintenance Service',
      builder: (ctx) => _MaintenanceFormSheet(
        vehicleId: widget.vehicleId,
        existingRecord: record,
        provider: provider,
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
        AppToast.success(
          context,
          'Document deleted successfully',
          title: 'Document deleted',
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
        AppToast.success(
          context,
          'Maintenance record deleted successfully',
          title: 'Record deleted',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VehicleDetailProvider>();
    final auth = context.watch<AuthProvider>();
    final isAdmin = auth.isAdmin && !widget.readOnly;
    final isUserOnly = auth.isUser;
    final canWriteMaintenance =
        isAdmin || (auth.isDriver && widget.allowMaintenanceWrite);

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
        key: const Key('vehicle-detail-scroll-view'),
        controller: ShellScrollController.maybeOf(context),
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 600
              ? AppSpacing.s24
              : AppSpacing.xxl,
        ),
        child: AppEntrance(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Back Button & Actions Row
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 520;
                  void goBack() {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go('/vehicles');
                    }
                  }

                  final backButton = compact
                      ? IconButton(
                          onPressed: goBack,
                          icon: const Icon(Icons.arrow_back_rounded),
                          tooltip: 'Back to vehicles',
                        )
                      : OutlinedButton.icon(
                          onPressed: goBack,
                          icon: const Icon(Icons.arrow_back_rounded, size: 18),
                          label: const Text('Back to vehicles'),
                        );

                  return Row(
                    children: [
                      backButton,
                      const Spacer(),
                      if (isAdmin)
                        FilledButton.icon(
                          key: const Key('vehicle-detail-edit-button'),
                          onPressed: () =>
                              context.go('/vehicles/${vehicle.id}/edit'),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: Text(compact ? 'Edit' : 'Edit vehicle'),
                          style: compact
                              ? FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.s12,
                                    vertical: AppSpacing.s12,
                                  ),
                                )
                              : null,
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpacing.md),

              // Gradient Header Card
              Container(
                key: const Key('vehicle-detail-header'),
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
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                    const SizedBox(width: AppSpacing.s16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: AppSpacing.s12,
                            runSpacing: AppSpacing.s8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                vehicle.vehicleNumber,
                                style: AppTextStyles.h2.copyWith(
                                  color: AppColors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              StatusBadge(status: vehicle.status),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.s8),
                          Text(
                            '${vehicle.brand} ${vehicle.model} • ${vehicle.vehicleType} • ${vehicle.company}',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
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
                    return AbsorbPointer(
                      absorbing: isUserOnly,
                      child: TabBar(
                        controller: _tabController,
                        isScrollable: isScrollable,
                        tabAlignment: isScrollable
                            ? TabAlignment.start
                            : TabAlignment.fill,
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
                                if (isUserOnly) ...[
                                  const Icon(
                                    Icons.lock_outline,
                                    size: AppSpacing.s16,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: AppSpacing.s8),
                                ],
                                const Text('Documents'),
                                if (!isUserOnly &&
                                    provider.documents.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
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
                                if (isUserOnly) ...[
                                  const Icon(
                                    Icons.lock_outline,
                                    size: AppSpacing.s16,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: AppSpacing.s8),
                                ],
                                const Text('Maintenance'),
                                if (!isUserOnly &&
                                    provider.maintenanceSummary != null &&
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
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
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
                      ),
                    );
                  },
                ),
              ),
              if (isUserOnly)
                Padding(
                  key: const Key('vehicle-detail-tabs-locked-notice'),
                  padding: const EdgeInsets.only(top: AppSpacing.s8),
                  child: Text(
                    'Documents and maintenance are locked for your role.',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.xl),

              // Tab View Content
              AnimatedBuilder(
                animation: _tabController,
                builder: (context, _) {
                  final activeTab = isUserOnly ? 0 : _tabController.index;
                  switch (activeTab) {
                    case 0:
                      return _buildOverviewTab(vehicle, isAdmin);
                    case 1:
                      return _buildDocumentsTab(provider, isAdmin);
                    case 2:
                      return _buildMaintenanceTab(
                        provider,
                        canWriteMaintenance: canWriteMaintenance,
                        canDeleteMaintenance: isAdmin,
                      );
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
  Widget _buildOverviewTab(Vehicle vehicle, bool isAdmin) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildAlertStrip(vehicle),
        const SizedBox(height: AppSpacing.s16),
        SectionCard(
          title: 'Vehicle information',
          helperText: 'Identifiers and audit details for this fleet record.',
          icon: Icons.directions_car_rounded,
          child: _InfoGrid(
            tiles: [
              InfoTile(label: 'Vehicle ID', value: vehicle.id.toString()),
              InfoTile(
                label: 'Registration Number',
                value: vehicle.vehicleNumber,
              ),
              InfoTile(
                label: 'Make & Model',
                value: '${vehicle.brand} ${vehicle.model}'.trim(),
              ),
              InfoTile(label: 'Vehicle Type', value: vehicle.vehicleType),
              InfoTile(label: 'Company', value: vehicle.company),
              InfoTile(
                label: 'Fleet Status',
                value: vehicle.status,
                trailing: StatusBadge(status: vehicle.status),
              ),
              InfoTile(
                label: 'Created',
                value: _formatTimestamp(vehicle.createdAt),
              ),
              InfoTile(
                label: 'Last Updated',
                value: _formatTimestamp(vehicle.updatedAt),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        SectionCard(
          title: 'Document health',
          helperText: 'Counts are calculated by the server.',
          icon: Icons.description_outlined,
          child: _InfoGrid(
            tiles: [
              InfoTile(
                label: 'Expired Documents',
                value: vehicle.expiredDocumentCount.toString(),
              ),
              InfoTile(
                label: 'Expiring Soon',
                value: vehicle.expiringSoonDocumentCount.toString(),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        _buildDriverSection(vehicle.driver, isAdmin),
      ],
    );
  }

  Widget _buildAlertStrip(Vehicle vehicle) {
    return Wrap(
      spacing: AppSpacing.s8,
      runSpacing: AppSpacing.s8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StatusBadge(status: vehicle.status),
        if (vehicle.expiredDocumentCount > 0)
          _SummaryPill(
            icon: Icons.error_outline_rounded,
            label: '${vehicle.expiredDocumentCount} expired document(s)',
            foreground: AppColors.danger,
            background: AppColors.dangerTint,
          ),
        if (vehicle.expiringSoonDocumentCount > 0)
          _SummaryPill(
            icon: Icons.schedule_rounded,
            label: '${vehicle.expiringSoonDocumentCount} expiring soon',
            foreground: AppColors.warning,
            background: AppColors.warningTint,
          ),
      ],
    );
  }

  Widget _buildDriverSection(DriverSummary? driver, bool isAdmin) {
    if (driver == null) {
      return SectionCard(
        title: 'Assigned driver',
        helperText: 'The vehicle currently has no verified driver assigned.',
        icon: Icons.person_off_outlined,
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
                  style: AppTextStyles.bodySmall,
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
      InfoTile(label: 'Verification', value: driver.verificationStatus ?? '—'),
      if (driver.licenseNumber != null && driver.licenseNumber!.isNotEmpty)
        InfoTile(label: 'License Number', value: driver.licenseNumber!),
      if (driver.dateOfBirth != null)
        InfoTile(
          label: 'Date of Birth',
          value: _formatDate(driver.dateOfBirth),
        ),
      if (driver.address != null && driver.address!.isNotEmpty)
        InfoTile(label: 'Address', value: driver.address!),
    ];

    return SectionCard(
      title: 'Assigned driver',
      helperText: 'Details supplied by the driver profile API.',
      icon: Icons.person_outline_rounded,
      trailing: isAdmin
          ? TextButton.icon(
              key: const Key('vehicle-detail-driver-profile-button'),
              onPressed: () => context.go('/drivers/${driver.id}'),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Profile'),
            )
          : null,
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

  String _formatTimestamp(DateTime? value) {
    if (value == null) return '—';
    return DateFormat('d MMM yyyy, HH:mm').format(value.toLocal());
  }

  // ---------------------------------------------------------------------------
  // OVERVIEW HELPERS
  // ---------------------------------------------------------------------------
  Widget _buildDocumentCard(VehicleDocument doc, bool isAdmin) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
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
                  borderRadius: BorderRadius.circular(AppRadius.input),
                ),
                child: const Icon(
                  Icons.description,
                  color: AppColors.primary,
                  size: AppSpacing.s24,
                ),
              ),
              ExpiryBadge(status: doc.expiryStatus),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            doc.name,
            style: AppTextStyles.labelLarge.copyWith(
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            doc.documentType,
            style: AppTextStyles.bodySmall.copyWith(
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
          if (doc.issueDate != null && doc.issueDate!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s4),
              child: Text(
                'Issued: ${doc.issueDate}',
                style: AppTextStyles.bodySmall,
              ),
            ),
          if (doc.notes != null && doc.notes!.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s4),
              child: Text(
                'Notes: ${doc.notes}',
                style: AppTextStyles.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.s4),
            child: Text(
              'Uploaded by ${doc.uploadedByName}',
              style: AppTextStyles.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Spacer(),
          const Divider(color: AppColors.border),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(doc.fileSizeFormatted, style: AppTextStyles.bodySmall),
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
                      key: Key('vehicle-document-edit-${doc.id}'),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      tooltip: 'Edit document',
                      onPressed: () => _showDocumentSheet(doc: doc),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: AppColors.danger,
                      ),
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
            message: 'Registration papers, insurance certificates, and tax tokens can be stored here.',
            actionLabel: isAdmin ? 'Upload Document' : null,
            onAction: isAdmin ? () => _showDocumentSheet() : null,
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 380,
              mainAxisExtent: 360,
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

  // ---------------------------------------------------------------------------
  // TAB 3: MAINTENANCE
  // ---------------------------------------------------------------------------
  Widget _buildMaintenanceTab(
    VehicleDetailProvider provider, {
    required bool canWriteMaintenance,
    required bool canDeleteMaintenance,
  }) {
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
            if (canWriteMaintenance)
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
        if (provider.isLoadingMaintenance &&
            provider.maintenanceRecords.isEmpty)
          const SkeletonTableRows(rows: 5)
        else if (provider.maintenanceRecords.isEmpty)
          EmptyState(
            icon: Icons.car_repair_outlined,
            title: 'No maintenance records found',
            message: 'Regular service, oil changes, tire rotations and repairs will appear here.',
            actionLabel: canWriteMaintenance ? 'Log First Service' : null,
            onAction: canWriteMaintenance
                ? () => _showMaintenanceSheet()
                : null,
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
                        border: Border(
                          bottom: BorderSide(color: AppColors.border),
                        ),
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
                            bottom: BorderSide(color: AppColors.border),
                          ),
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Text(
                              rec.serviceDate,
                              style: AppTextStyles.labelMedium,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Text(
                              rec.maintenanceType,
                              style: AppTextStyles.bodyMedium,
                            ),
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
                            child: Text(
                              rec.workshop,
                              style: AppTextStyles.bodyMedium,
                            ),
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
                                if (canWriteMaintenance)
                                  IconButton(
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 18,
                                    ),
                                    onPressed: () =>
                                        _showMaintenanceSheet(record: rec),
                                    tooltip: 'Edit record',
                                  ),
                                if (canDeleteMaintenance)
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 18,
                                      color: AppColors.danger,
                                    ),
                                    onPressed: () =>
                                        _handleDeleteMaintenance(rec),
                                    tooltip: 'Delete record',
                                  ),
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
            onPageChanged: (newPage) => provider.setMaintenancePage(newPage),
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
                style: AppTextStyles.bodySmall,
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

class _SummaryPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color foreground;
  final Color background;

  const _SummaryPill({
    required this.icon,
    required this.label,
    required this.foreground,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s12,
        vertical: AppSpacing.s8,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: foreground.withValues(alpha: 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: foreground),
          const SizedBox(width: AppSpacing.s8),
          Text(
            label,
            style: AppTextStyles.label.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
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
  final VehicleDetailProvider provider;

  const _DocumentFormSheet({
    required this.vehicleId,
    required this.provider,
    this.existingDocument,
  });

  bool get isEditing => existingDocument != null;

  @override
  State<_DocumentFormSheet> createState() => _DocumentFormSheetState();
}

class _DocumentFormSheetState extends State<_DocumentFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _documentNumberController = TextEditingController();
  final _issueDateController = TextEditingController();
  final _expiryDateController = TextEditingController();
  final _notesController = TextEditingController();

  late String _selectedType;
  String? _uploadId;
  bool _isSaving = false;

  bool get _expiryRequired => _selectedType != 'OTHER';

  @override
  void initState() {
    super.initState();
    final document = widget.existingDocument;
    if (document != null) {
      _documentNumberController.text = document.documentNumber ?? '';
      _issueDateController.text = document.issueDate ?? '';
      _expiryDateController.text = document.expiryDate ?? '';
      _notesController.text = document.notes ?? '';
      _selectedType =
          VehicleDocument.documentTypes.contains(document.documentType)
          ? document.documentType
          : 'OTHER';
    } else {
      _selectedType = 'REGISTRATION';
    }
  }

  @override
  void dispose() {
    _documentNumberController.dispose();
    _issueDateController.dispose();
    _expiryDateController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    if (!widget.isEditing && (_uploadId == null || _uploadId!.isEmpty)) {
      AppToast.error(
        context,
        'Please upload a document file (PDF or image).',
        title: 'File required',
      );
      return;
    }

    setState(() => _isSaving = true);
    widget.provider.clearErrors();

    final documentNumber = _documentNumberController.text.trim();
    final issueDate = _issueDateController.text.trim();
    final expiryDate = _expiryDateController.text.trim();
    final notes = _notesController.text.trim();

    final bool success;
    if (widget.isEditing) {
      success = await widget.provider.updateDocument(
        vehicleId: widget.vehicleId,
        documentId: widget.existingDocument!.id,
        documentType: _selectedType,
        documentNumber: documentNumber,
        issueDate: issueDate,
        expiryDate: expiryDate,
        notes: notes,
        uploadId: _uploadId,
      );
    } else {
      success = await widget.provider.addDocument(
        vehicleId: widget.vehicleId,
        documentType: _selectedType,
        documentNumber: documentNumber,
        issueDate: issueDate,
        expiryDate: expiryDate,
        notes: notes,
        uploadId: _uploadId!,
      );
    }

    if (!mounted) return;
    setState(() => _isSaving = false);
    if (success) {
      AppToast.success(
        context,
        widget.isEditing
            ? 'Document updated successfully'
            : 'Document uploaded successfully',
        title: widget.isEditing ? 'Document updated' : 'Document uploaded',
      );
      Navigator.of(context).pop();
    } else {
      final fieldErrors = widget.provider.fieldErrors.values;
      final message =
          widget.provider.actionError ??
          (fieldErrors.isEmpty ? null : fieldErrors.first) ??
          'Unable to save the document. Please try again.';
      AppToast.error(context, message, title: 'Document not saved');
    }
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 365)),
      firstDate: DateTime(2000),
      lastDate: DateTime(2050),
    );
    if (picked != null && mounted) {
      setState(() => controller.text = DateFormat('yyyy-MM-dd').format(picked));
    }
  }

  String? _validateDate(String? value, {required bool isRequired}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return isRequired ? 'Expiry date is required' : null;
    }
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text) ||
        DateTime.tryParse(text) == null) {
      return 'Use YYYY-MM-DD';
    }
    return null;
  }

  Widget _buildDateField({
    required String fieldKey,
    required String label,
    required TextEditingController controller,
    required bool isRequired,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isRequired ? '$label *' : '$label (optional)',
          style: AppTextStyles.labelMedium,
        ),
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          key: Key(fieldKey),
          controller: controller,
          readOnly: true,
          onTap: () => _pickDate(controller),
          validator: (value) => _validateDate(value, isRequired: isRequired),
          decoration: InputDecoration(
            hintText: 'YYYY-MM-DD',
            filled: true,
            fillColor: AppColors.surface,
            suffixIcon: controller.text.isEmpty
                ? const Icon(Icons.calendar_today, size: AppSpacing.lg)
                : IconButton(
                    icon: const Icon(Icons.clear, size: AppSpacing.lg),
                    onPressed: () => setState(() => controller.clear()),
                  ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              borderSide: const BorderSide(color: AppColors.border),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.input),
      borderSide: const BorderSide(color: AppColors.border),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            UploadField(
              label: widget.isEditing
                  ? 'Document File (PDF or Image, max 5MB)'
                  : 'Document File (PDF or Image, max 5MB) *',
              purpose: UploadPurpose.vehicleDocument,
              initialFileUrl: widget.existingDocument?.fileUrl,
              initialFileName: widget.existingDocument?.fileName,
              onUploadSuccess: (uploadId, _) {
                setState(() => _uploadId = uploadId);
              },
              onRemove: () {
                setState(() => _uploadId = null);
              },
            ),
            const SizedBox(height: AppSpacing.lg),

            Text('Document Type *', style: AppTextStyles.labelMedium),
            const SizedBox(height: AppSpacing.xs),
            DropdownButtonFormField<String>(
              key: const Key('document-type-field'),
              initialValue: _selectedType,
              items: VehicleDocument.documentTypes
                  .map(
                    (type) => DropdownMenuItem(value: type, child: Text(type)),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _selectedType = value);
              },
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.surface,
                border: inputBorder,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            Text('Document Number', style: AppTextStyles.labelMedium),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              key: const Key('document-number-field'),
              controller: _documentNumberController,
              validator: (value) {
                if ((value?.trim().length ?? 0) > 50) {
                  return 'Document number must not exceed 50 characters';
                }
                return null;
              },
              decoration: InputDecoration(
                hintText: 'e.g. INS-2026-001',
                filled: true,
                fillColor: AppColors.surface,
                border: inputBorder,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            _buildDateField(
              fieldKey: 'issue-date-field',
              label: 'Issue Date',
              controller: _issueDateController,
              isRequired: false,
            ),
            const SizedBox(height: AppSpacing.lg),
            _buildDateField(
              fieldKey: 'expiry-date-field',
              label: 'Expiry Date',
              controller: _expiryDateController,
              isRequired: _expiryRequired,
            ),
            const SizedBox(height: AppSpacing.lg),

            Text('Notes', style: AppTextStyles.labelMedium),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              key: const Key('document-notes-field'),
              controller: _notesController,
              maxLines: 3,
              validator: (value) {
                if ((value?.trim().length ?? 0) > 500) {
                  return 'Notes must not exceed 500 characters';
                }
                return null;
              },
              decoration: InputDecoration(
                hintText: 'Optional details about this document',
                filled: true,
                fillColor: AppColors.surface,
                border: inputBorder,
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),

            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                key: const Key('document-save-button'),
                onPressed: _isSaving ? null : _handleSave,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.cardBackground,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.input),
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
  final VehicleDetailProvider provider;

  const _MaintenanceFormSheet({
    required this.vehicleId,
    this.existingRecord,
    required this.provider,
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

  String _selectedType = 'ROUTINE_SERVICE';
  bool _isSaving = false;

  static const List<String> _types = [
    'ROUTINE_SERVICE',
    'REPAIR',
    'INSPECTION',
    'OIL_CHANGE',
    'TIRE_REPLACEMENT',
    'BATTERY',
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
      _serviceDateController.text = DateFormat('yyyy-MM-dd')
          .format(DateTime.now());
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
      AppToast.error(
        context,
        'Please enter a valid cost (0 or greater).',
        title: 'Invalid cost',
      );
      return;
    }

    setState(() => _isSaving = true);
    final provider = widget.provider;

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
        AppToast.success(
          context,
          widget.isEditing
              ? 'Maintenance record updated'
              : 'Service logged successfully',
          title: widget.isEditing ? 'Record updated' : 'Service logged',
        );
        Navigator.of(context).pop();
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
                  _serviceDateController.text = DateFormat('yyyy-MM-dd')
                      .format(picked);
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
            Text(
              'Cost (${AppConfig.currency}) *',
              style: AppTextStyles.labelMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              controller: _costController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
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
            Text(
              'Workshop / Service Center *',
              style: AppTextStyles.labelMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              controller: _workshopController,
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Workshop is required';
                }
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
            Text(
              'Notes & Remarks (Optional)',
              style: AppTextStyles.labelMedium,
            ),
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
                hintText:
                    'Describe service, parts replaced, recommendations...',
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
                        widget.isEditing
                            ? 'Save Changes'
                            : 'Log Service Record',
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
