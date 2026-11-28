import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/vehicle.dart';
import '../providers/auth_provider.dart';
import '../providers/vehicle_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';
import '../widgets/app_avatar.dart';
import '../widgets/app_toast.dart';
import '../widgets/badges.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/pager.dart';
import '../widgets/skeletons.dart';
import '../widgets/vehicle_form_dialog.dart';

class VehicleListScreen extends StatefulWidget {
  final bool showNavBar;
  final void Function(BuildContext context, [Vehicle? vehicle])?
  onNavigateToForm;
  final void Function(BuildContext context, Vehicle vehicle)? onDeleteVehicle;

  const VehicleListScreen({
    super.key,
    this.showNavBar = true,
    this.onNavigateToForm,
    this.onDeleteVehicle,
  });

  @override
  State<VehicleListScreen> createState() => _VehicleListScreenState();
}

class _VehicleListScreenState extends State<VehicleListScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _filtersExpanded = false;

  static const List<String> _statusOptions = [
    'ACTIVE',
    'INACTIVE',
    'MAINTENANCE',
  ];

  static const List<String> _typeOptions = [
    'CAR',
    'VAN',
    'TRUCK',
    'BUS',
    'MOTORCYCLE',
    'OTHER',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<VehicleProvider>();
      _searchController.text = provider.searchQuery;
      provider.fetchVehicles();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleDelete(Vehicle vehicle) async {
    if (widget.onDeleteVehicle != null) {
      widget.onDeleteVehicle!(context, vehicle);
      return;
    }
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Delete Vehicle',
      message:
          'Are you sure you want to delete ${vehicle.vehicleNumber} (${vehicle.brand} ${vehicle.model})? All attached documents and maintenance records will also be deleted.',
      confirmLabel: 'Delete Vehicle',
      destructive: true,
    );

    if (confirmed && mounted) {
      try {
        await context.read<VehicleProvider>().deleteVehicle(vehicle.id);
        if (mounted) {
          AppToast.success(
            context,
            'Vehicle ${vehicle.vehicleNumber} was successfully deleted.',
            title: 'Vehicle deleted',
          );
        }
      } catch (_) {
        if (mounted) {
          AppToast.error(
            context,
            'Unable to delete the vehicle. Please try again.',
            title: 'Delete failed',
          );
        }
      }
    }
  }

  Future<void> _openVehicleForm([Vehicle? vehicle]) async {
    if (widget.onNavigateToForm != null) {
      widget.onNavigateToForm!(context, vehicle);
      return;
    }
    await VehicleFormDialog.show(context, vehicle);
  }

  void _openVehicleDetail(Vehicle vehicle) {
    context.go('/vehicles/${vehicle.id}');
  }

  Future<void> _handleQuickStatusChange(
    Vehicle vehicle,
    String newStatus,
  ) async {
    if (vehicle.status == newStatus) return;
    final success = await context.read<VehicleProvider>().patchVehicleStatus(
      vehicle.id,
      newStatus,
    );
    if (success && mounted) {
      AppToast.info(
        context,
        'Status of ${vehicle.vehicleNumber} changed to $newStatus',
        title: 'Status updated',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehicleProvider = context.watch<VehicleProvider>();
    final authProvider = context.watch<AuthProvider>();
    final isAdmin = authProvider.isAdmin;
    final isDesktop = MediaQuery.of(context).size.width >= 700;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: AppEntrance(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Page Header & Top CTA
              LayoutBuilder(
                builder: (context, constraints) {
                  final titleColumn = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Fleet Vehicles',
                        style: AppTextStyles.h1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Monitor, filter, and manage corporate fleet inventory.',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  );
                  Widget? registerButton;
                  if (isAdmin) {
                    registerButton = ElevatedButton.icon(
                      key: const Key('register-vehicle-button'),
                      onPressed: () => _openVehicleForm(),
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
                          borderRadius: BorderRadius.circular(AppRadius.input),
                        ),
                      ),
                    );
                  }

                  if (constraints.maxWidth < 600) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        titleColumn,
                        if (registerButton != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          registerButton,
                        ],
                      ],
                    );
                  }

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: titleColumn),
                      ?registerButton,
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpacing.xl),

              // Search & Filter Toolbar Card
              Container(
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
                  children: [
                    Row(
                      children: [
                        // Search bar
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: (v) => vehicleProvider.setSearchQuery(v),
                            decoration: InputDecoration(
                              hintText: 'Search by vehicle number, brand, model, company...',
                              prefixIcon: const Icon(Icons.search, size: 20),
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 18),
                                      onPressed: () {
                                        _searchController.clear();
                                        vehicleProvider.setSearchQuery('');
                                      },
                                    )
                                  : null,
                              filled: true,
                              fillColor: AppColors.surface,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                                vertical: AppSpacing.sm,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),

                        // Filters Toggle Button with Badge Count
                        OutlinedButton.icon(
                          onPressed: () {
                            setState(() {
                              _filtersExpanded = !_filtersExpanded;
                            });
                          },
                          icon: Icon(
                            _filtersExpanded
                                ? Icons.filter_list_off
                                : Icons.filter_list,
                            size: 18,
                            color: vehicleProvider.activeFiltersCount > 0
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                          label: Row(
                            children: [
                              Text(
                                'Filters',
                                style: AppTextStyles.labelMedium.copyWith(
                                  color: vehicleProvider.activeFiltersCount > 0
                                      ? AppColors.primary
                                      : AppColors.textPrimary,
                                ),
                              ),
                              if (vehicleProvider.activeFiltersCount > 0) ...[
                                const SizedBox(width: AppSpacing.xs),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${vehicleProvider.activeFiltersCount}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                              vertical: AppSpacing.md,
                            ),
                            side: BorderSide(
                              color: vehicleProvider.activeFiltersCount > 0
                                  ? AppColors.primary
                                  : AppColors.border,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Expandable Filter Panel
                    AnimatedCrossFade(
                      firstChild: const SizedBox.shrink(),
                      secondChild: Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Divider(color: AppColors.border),
                            const SizedBox(height: AppSpacing.md),

                            // Filter Row 1: Status & Driver Assigned
                            Wrap(
                              spacing: AppSpacing.xl,
                              runSpacing: AppSpacing.md,
                              children: [
                                // Status Filter
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Status',
                                      style: AppTextStyles.labelSmall,
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Wrap(
                                      spacing: AppSpacing.xs,
                                      children: [
                                        _buildFilterChip(
                                          label: 'All',
                                          selected:
                                              vehicleProvider.status == null,
                                          onSelected: () => vehicleProvider
                                              .setStatusFilter(null),
                                        ),
                                        for (final s in _statusOptions)
                                          _buildFilterChip(
                                            label: s,
                                            selected:
                                                vehicleProvider.status == s,
                                            onSelected: () => vehicleProvider
                                                .setStatusFilter(s),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),

                                // Driver Assignment Filter
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Driver Assigned',
                                      style: AppTextStyles.labelSmall,
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Wrap(
                                      spacing: AppSpacing.xs,
                                      children: [
                                        _buildFilterChip(
                                          label: 'All',
                                          selected:
                                              vehicleProvider.driverAssigned ==
                                              null,
                                          onSelected: () => vehicleProvider
                                              .setDriverAssignedFilter(null),
                                        ),
                                        _buildFilterChip(
                                          label: 'Assigned',
                                          selected:
                                              vehicleProvider.driverAssigned ==
                                              true,
                                          onSelected: () => vehicleProvider
                                              .setDriverAssignedFilter(true),
                                        ),
                                        _buildFilterChip(
                                          label: 'Unassigned',
                                          selected:
                                              vehicleProvider.driverAssigned ==
                                              false,
                                          onSelected: () => vehicleProvider
                                              .setDriverAssignedFilter(false),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),

                                // Document Alert Filter
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Document Alerts',
                                      style: AppTextStyles.labelSmall,
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Wrap(
                                      spacing: AppSpacing.xs,
                                      children: [
                                        _buildFilterChip(
                                          label: 'All',
                                          selected:
                                              vehicleProvider.documentAlert ==
                                              null,
                                          onSelected: () => vehicleProvider
                                              .setDocumentAlertFilter(null),
                                        ),
                                        _buildFilterChip(
                                          label: 'Expired',
                                          selected:
                                              vehicleProvider.documentAlert ==
                                              'EXPIRED',
                                          onSelected: () => vehicleProvider
                                              .setDocumentAlertFilter(
                                                'EXPIRED',
                                              ),
                                        ),
                                        _buildFilterChip(
                                          label: 'Expiring Soon',
                                          selected:
                                              vehicleProvider.documentAlert ==
                                              'EXPIRING_SOON',
                                          onSelected: () => vehicleProvider
                                              .setDocumentAlertFilter(
                                                'EXPIRING_SOON',
                                              ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),

                            // Filter Row 2: Vehicle Type & Reset Action
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final vehicleTypeFilter = Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Vehicle Type',
                                      style: AppTextStyles.labelSmall,
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.md,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.surface,
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.input,
                                        ),
                                        border: Border.all(
                                          color: AppColors.border,
                                        ),
                                      ),
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<String?>(
                                          value: vehicleProvider.vehicleType,
                                          hint: const Text('All Types'),
                                          items: [
                                            const DropdownMenuItem(
                                              value: null,
                                              child: Text('All Types'),
                                            ),
                                            for (final t in _typeOptions)
                                              DropdownMenuItem(
                                                value: t,
                                                child: Text(t),
                                              ),
                                          ],
                                          onChanged: (v) => vehicleProvider
                                              .setVehicleTypeFilter(v),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                                final resetAction =
                                    vehicleProvider.activeFiltersCount > 0
                                    ? TextButton.icon(
                                        onPressed: () {
                                          _searchController.clear();
                                          vehicleProvider.resetFilters();
                                        },
                                        icon: const Icon(
                                          Icons.refresh,
                                          size: 16,
                                        ),
                                        label: const Text('Reset All Filters'),
                                      )
                                    : null;

                                if (constraints.maxWidth < 600) {
                                  return Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    spacing: AppSpacing.md,
                                    runSpacing: AppSpacing.sm,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      vehicleTypeFilter,
                                      ?resetAction,
                                    ],
                                  );
                                }
                                return Row(
                                  children: [
                                    vehicleTypeFilter,
                                    const Spacer(),
                                    ?resetAction,
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      crossFadeState: _filtersExpanded
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      duration: Motion.base,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              // Error display
              if (vehicleProvider.errorMessage != null) ...[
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
                          vehicleProvider.errorMessage!,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: () => vehicleProvider.fetchVehicles(),
                        tooltip: 'Retry',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Content Area: Loading, Empty, or Data
              if (vehicleProvider.isLoading)
                const SkeletonTableRows(rows: 8)
              else if (vehicleProvider.vehicles.isEmpty)
                EmptyState(
                  icon: Icons.directions_car_outlined,
                  title:
                      vehicleProvider.activeFiltersCount > 0 ||
                          _searchController.text.isNotEmpty
                      ? 'No vehicles match your search or filters'
                      : 'No vehicles in the fleet yet',
                  message:
                      vehicleProvider.activeFiltersCount > 0 ||
                          _searchController.text.isNotEmpty
                      ? 'Try adjusting your search criteria or resetting filters.'
                      : (isAdmin
                            ? 'Get started by registering the first company vehicle.'
                            : 'No fleet vehicles have been added to the system.'),
                  actionLabel:
                      vehicleProvider.activeFiltersCount > 0 ||
                          _searchController.text.isNotEmpty
                      ? 'Clear Filters'
                      : (isAdmin ? 'Register Vehicle' : null),
                  onAction:
                      vehicleProvider.activeFiltersCount > 0 ||
                          _searchController.text.isNotEmpty
                      ? () {
                          _searchController.clear();
                          vehicleProvider.resetFilters();
                        }
                      : (isAdmin
                            ? () => _openVehicleForm()
                            : null),
                )
              else if (isDesktop)
                _buildDesktopTable(vehicleProvider, isAdmin)
              else
                _buildMobileCardList(vehicleProvider, isAdmin),

              const SizedBox(height: AppSpacing.xl),

              // Pager
              if (!vehicleProvider.isLoading &&
                  vehicleProvider.pagedVehicles.totalElements > 0)
                SizedBox(
                  key: const Key('vehicles-pager'),
                  width: double.infinity,
                  child: Pager(
                    page: vehicleProvider.page,
                    size: vehicleProvider.size,
                    totalElements: vehicleProvider.pagedVehicles.totalElements,
                    totalPages: vehicleProvider.pagedVehicles.totalPages,
                    first: vehicleProvider.pagedVehicles.first,
                    last: vehicleProvider.pagedVehicles.last,
                    onPageChanged: (newPage) => vehicleProvider.setPage(newPage),
                    onSizeChanged: (newSize) =>
                        vehicleProvider.setPageSize(newSize),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool selected,
    required VoidCallback onSelected,
  }) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      selectedColor: AppColors.primaryTint,
      checkmarkColor: AppColors.primary,
      labelStyle: TextStyle(
        color: selected ? AppColors.primary : AppColors.textSecondary,
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        fontSize: 12,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,
        ),
      ),
    );
  }

  Widget _buildDesktopTable(VehicleProvider provider, bool isAdmin) {
    return Container(
      key: const Key('vehicles-table'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tableWidth = math.max(constraints.maxWidth, 1024.0);
          final dynamicSpacing = math.max(
            AppSpacing.s24,
            AppSpacing.s24 + (tableWidth - 1024.0) / 7,
          );
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: tableWidth),
              child: DataTable(
                columnSpacing: dynamicSpacing,
                horizontalMargin: AppSpacing.s24,
                headingRowColor: WidgetStateProperty.all(AppColors.background),
                columns: const [
                  DataColumn(label: Text('VEHICLE NUMBER')),
                  DataColumn(label: Text('MAKE & MODEL')),
                  DataColumn(label: Text('TYPE')),
                  DataColumn(label: Text('COMPANY')),
                  DataColumn(label: Text('ASSIGNED DRIVER')),
                  DataColumn(label: Text('ALERTS')),
                  DataColumn(label: Text('ACTIONS')),
                ],
                rows: provider.vehicles.map((vehicle) {
                  return DataRow(
                    cells: [
                      // 1. Vehicle Number + Status Badge
                      DataCell(
                        InkWell(
                          onTap: () => _openVehicleDetail(vehicle),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                vehicle.vehicleNumber,
                                style: AppTextStyles.body.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.s8),
                              if (isAdmin)
                                PopupMenuButton<String>(
                                  tooltip: 'Change status',
                                  onSelected: (newStatus) =>
                                      _handleQuickStatusChange(
                                        vehicle,
                                        newStatus,
                                      ),
                                  itemBuilder: (ctx) => [
                                    for (final s in _statusOptions)
                                      PopupMenuItem(
                                        value: s,
                                        child: Row(
                                          children: [
                                            StatusBadge(status: s),
                                            if (vehicle.status == s) ...[
                                              const SizedBox(width: 8),
                                              const Icon(
                                                Icons.check,
                                                size: 16,
                                                color: AppColors.primary,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                  ],
                                  child: StatusBadge(status: vehicle.status),
                                )
                              else
                                StatusBadge(status: vehicle.status),
                            ],
                          ),
                        ),
                      ),

                      // 2. Make & Model
                      DataCell(
                        Text(
                          '${vehicle.brand} ${vehicle.model}',
                          style: AppTextStyles.body,
                        ),
                      ),

                      // 3. Type
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s8,
                            vertical: AppSpacing.s4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(
                              AppRadius.input,
                            ),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            vehicle.vehicleType,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),

                      // 4. Company
                      DataCell(
                        Text(vehicle.company, style: AppTextStyles.body),
                      ),

                      // 5. Assigned Driver
                      DataCell(
                        vehicle.driver != null
                            ? InkWell(
                                onTap: isAdmin
                                    ? () => context.go(
                                        '/drivers/${vehicle.driver!.id}',
                                      )
                                    : null,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AppAvatar(
                                      name: vehicle.driver!.fullName,
                                      imageUrl:
                                          vehicle.driver!.profilePictureUrl,
                                      size: AvatarSize.small,
                                    ),
                                    const SizedBox(width: AppSpacing.s8),
                                    Text(
                                      vehicle.driver!.fullName,
                                      style: AppTextStyles.bodySmall.copyWith(
                                        color: isAdmin
                                            ? AppColors.primary
                                            : AppColors.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : Text(
                                '—',
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                      ),

                      // 6. Alerts
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (vehicle.expiredDocumentCount > 0)
                              Padding(
                                padding: const EdgeInsets.only(
                                  right: AppSpacing.s8,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.s8,
                                    vertical: AppSpacing.s4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.dangerTint,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.input,
                                    ),
                                    border: Border.all(
                                      color: AppColors.danger.withAlpha(80),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.warning_amber_rounded,
                                        size: 14,
                                        color: AppColors.danger,
                                      ),
                                      const SizedBox(width: AppSpacing.s4),
                                      Text(
                                        '${vehicle.expiredDocumentCount} expired',
                                        style: const TextStyle(
                                          color: AppColors.danger,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (vehicle.expiringSoonDocumentCount > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.s8,
                                  vertical: AppSpacing.s4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.warningTint,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.input,
                                  ),
                                  border: Border.all(
                                    color: AppColors.warningTintBorder,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.access_time_rounded,
                                      size: 14,
                                      color: AppColors.warning,
                                    ),
                                    const SizedBox(width: AppSpacing.s4),
                                    Text(
                                      '${vehicle.expiringSoonDocumentCount} expiring',
                                      style: const TextStyle(
                                        color: AppColors.warning,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (vehicle.expiredDocumentCount == 0 &&
                                vehicle.expiringSoonDocumentCount == 0)
                              Text(
                                'None',
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),

                      // 7. Actions
                      DataCell(
                        PopupMenuButton<String>(
                          key: ValueKey('vehicle-actions-${vehicle.id}'),
                          tooltip: 'Actions',
                          onSelected: (action) {
                            if (action == 'view') {
                              _openVehicleDetail(vehicle);
                            } else if (action == 'edit') {
                              _openVehicleForm(vehicle);
                            } else if (action == 'delete') {
                              _handleDelete(vehicle);
                            }
                          },
                          itemBuilder: (context) => [
                            PopupMenuItem<String>(
                              key: ValueKey('view-vehicle-${vehicle.id}'),
                              value: 'view',
                              child: const Row(
                                children: [
                                  Icon(Icons.visibility_outlined, size: 18),
                                  SizedBox(width: AppSpacing.s8),
                                  Text('View Details'),
                                ],
                              ),
                            ),
                            if (isAdmin) ...[
                              PopupMenuItem<String>(
                                key: ValueKey('edit-vehicle-${vehicle.id}'),
                                value: 'edit',
                                child: const Row(
                                  children: [
                                    Icon(Icons.edit_outlined, size: 18),
                                    SizedBox(width: AppSpacing.s8),
                                    Text('Edit Vehicle'),
                                  ],
                                ),
                              ),
                              const PopupMenuDivider(),
                              PopupMenuItem<String>(
                                key: ValueKey('delete-vehicle-${vehicle.id}'),
                                value: 'delete',
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.delete_outline_rounded,
                                      size: 18,
                                      color: AppColors.danger,
                                    ),
                                    SizedBox(width: AppSpacing.s8),
                                    Text(
                                      'Delete Vehicle',
                                      style:
                                          TextStyle(color: AppColors.danger),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                          child: const Padding(
                            padding: EdgeInsets.all(AppSpacing.s8),
                            child: Icon(Icons.more_vert_rounded, size: 18),
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMobileCardList(VehicleProvider provider, bool isAdmin) {
    return Column(
      children: [
        for (final vehicle in provider.vehicles) ...[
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
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        vehicle.vehicleNumber,
                        style: AppTextStyles.labelLarge.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    StatusBadge(status: vehicle.status),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '${vehicle.brand} ${vehicle.model} • ${vehicle.vehicleType}',
                  style: AppTextStyles.bodyMedium,
                ),
                Text(
                  vehicle.company,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Flexible(
                      child: vehicle.driver != null
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppAvatar(
                                  name: vehicle.driver!.fullName,
                                  imageUrl: vehicle.driver!.profilePictureUrl,
                                  size: 24,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Flexible(
                                  child: Text(
                                    vehicle.driver!.fullName,
                                    style: AppTextStyles.bodySmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            )
                          : Text(
                              'Unassigned driver',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textTertiary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpacing.s4,
                  runSpacing: AppSpacing.s4,
                  children: [
                    TextButton(
                      onPressed: () => _openVehicleDetail(vehicle),
                      child: const Text('View'),
                    ),
                    if (isAdmin) ...[
                      TextButton(
                        onPressed: () => _openVehicleForm(vehicle),
                        child: const Text('Edit'),
                      ),
                      TextButton(
                        onPressed: () => _handleDelete(vehicle),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.danger,
                        ),
                        child: const Text('Delete'),
                      ),
                    ],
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
