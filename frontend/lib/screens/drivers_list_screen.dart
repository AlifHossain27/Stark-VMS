import 'dart:math' as math;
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
import '../widgets/filter_chip_bar.dart';
import '../widgets/pager.dart';
import '../widgets/skeletons.dart';

class DriversListScreen extends StatefulWidget {
  final DriverApiService? apiService;

  const DriversListScreen({super.key, this.apiService});

  @override
  State<DriversListScreen> createState() => _DriversListScreenState();
}

class _DriversListScreenState extends State<DriversListScreen> {
  late final DriverAdminProvider _provider;
  final _searchController = TextEditingController();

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
    _provider.loadDrivers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _provider.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(Driver driver) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Delete Driver',
      message:
          'Are you sure you want to permanently delete driver "${driver.fullName}"? This action cannot be undone.',
      confirmLabel: 'Delete Driver',
      destructive: true,
    );

    if (confirmed && mounted) {
      final success = await _provider.deleteDriver(driver.id);
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Driver "${driver.fullName}" deleted successfully.'),
            backgroundColor: AppColors.success,
          ),
        );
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
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 700;

    return ChangeNotifierProvider.value(
      value: _provider,
      child: Consumer<DriverAdminProvider>(
        builder: (context, provider, _) {
          final drivers = provider.drivers;
          final total = provider.pagedDrivers.totalElements;

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s24,
              vertical: AppSpacing.s24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header Row
                LayoutBuilder(
                  builder: (context, constraints) {
                    final stackHeader = constraints.maxWidth < 700;
                    final titleBlock = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'Drivers Directory',
                                style: AppTextStyles.h1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.s12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.s8,
                                vertical: AppSpacing.s4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryTint,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.card),
                              ),
                              child: Text(
                                '$total',
                                style: AppTextStyles.label.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.s4),
                        Text(
                          'Review, verify, and manage all registered drivers in the fleet.',
                          style: AppTextStyles.bodySmall,
                        ),
                      ],
                    );
                    final addButton = FilledButton.icon(
                      onPressed: () => context.go('/drivers/new'),
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                      label: const Text('Add driver'),
                    );
                    if (stackHeader) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          titleBlock,
                          const SizedBox(height: AppSpacing.s12),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: addButton,
                          ),
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: titleBlock),
                        const SizedBox(width: AppSpacing.s16),
                        addButton,
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.s20),

                // Toolbar Card (Search & Status Filter Chips)
                Container(
                  padding: const EdgeInsets.all(AppSpacing.s16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: AppColors.border),
                    boxShadow: AppShadows.card,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              onChanged: provider.setSearchQuery,
                              decoration: InputDecoration(
                                hintText:
                                    'Search by name, phone, email, license number...',
                                prefixIcon:
                                    const Icon(Icons.search_rounded, size: 20),
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.clear_rounded,
                                            size: 18),
                                        onPressed: () {
                                          _searchController.clear();
                                          provider.setSearchQuery('');
                                        },
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s12),
                      FilterChipBar<String?>(
                        selectedValue: provider.verificationStatus,
                        onSelected: provider.setVerificationFilter,
                        options: const [
                          FilterChipOption(value: null, label: 'All Drivers'),
                          FilterChipOption(
                            value: 'PENDING',
                            label: 'Pending Review',
                          ),
                          FilterChipOption(value: 'VERIFIED', label: 'Verified'),
                          FilterChipOption(value: 'REJECTED', label: 'Rejected'),
                          FilterChipOption(
                            value: 'INCOMPLETE',
                            label: 'Incomplete',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s20),

                // Content View: Skeleton, Error, Empty, Desktop Table, or Mobile Cards
                if (provider.isLoadingList) ...[
                  const SkeletonTableRows(rows: 5),
                ] else if (provider.listError != null) ...[
                  EmptyState(
                    icon: Icons.error_outline_rounded,
                    title: 'Failed to Load Drivers',
                    message: provider.listError!,
                    actionLabel: 'Try Again',
                    actionIcon: Icons.refresh_rounded,
                    onAction: provider.loadDrivers,
                  ),
                ] else if (drivers.isEmpty) ...[
                  if (provider.searchQuery.isNotEmpty ||
                      provider.verificationStatus != null)
                    EmptyState(
                      icon: Icons.filter_alt_off_outlined,
                      title: 'No Matching Drivers',
                      message:
                          'No drivers matched your active search or filters. Try clearing your filters.',
                      actionLabel: 'Clear filters',
                      actionIcon: Icons.clear_all_rounded,
                      onAction: () {
                        _searchController.clear();
                        provider.setSearchQuery('');
                        provider.setVerificationFilter(null);
                      },
                    )
                  else
                    EmptyState(
                      icon: Icons.badge_outlined,
                      title: 'No Drivers Found',
                      message:
                          'There are currently no drivers in the system. Add your first driver profile now.',
                      actionLabel: 'Add driver',
                      actionIcon: Icons.person_add_rounded,
                      onAction: () => context.go('/drivers/new'),
                    ),
                ] else ...[
                  if (isDesktop)
                    _buildDesktopTable(context, drivers)
                  else
                    _buildMobileCards(context, drivers),
                  const SizedBox(height: AppSpacing.s16),
                  Pager(
                    page: provider.page,
                    size: provider.size,
                    totalElements: provider.pagedDrivers.totalElements,
                    totalPages: provider.pagedDrivers.totalPages,
                    first: provider.pagedDrivers.first,
                    last: provider.pagedDrivers.last,
                    onPageChanged: provider.setPage,
                    onSizeChanged: provider.setPageSize,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDesktopTable(BuildContext context, List<Driver> drivers) {
    return Container(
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
                  DataColumn(label: Text('DRIVER')),
                  DataColumn(label: Text('CONTACT')),
                  DataColumn(label: Text('LICENSE')),
                  DataColumn(label: Text('EXPIRY')),
                  DataColumn(label: Text('STATUS')),
                  DataColumn(label: Text('ASSIGNED VEHICLE')),
                  DataColumn(label: Text('ACTIONS')),
                ],
        rows: drivers.map((driver) {
          final assigned = driver.assignedVehicle;
          return DataRow(
            cells: [
              DataCell(
                InkWell(
                  onTap: () => context.go('/drivers/${driver.id}'),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppAvatar(
                        name: driver.fullName,
                        imageUrl: driver.profilePictureUrl,
                        size: AvatarSize.medium,
                        heroTag: 'driver-avatar-${driver.id}',
                      ),
                      const SizedBox(width: AppSpacing.s12),
                      Text(
                        driver.fullName,
                        style: AppTextStyles.body.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              DataCell(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      driver.phone ?? '—',
                      style: AppTextStyles.bodySmall.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (driver.email != null)
                      Text(
                        driver.email!,
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              DataCell(
                Text(
                  driver.licenseNumber ?? '—',
                  style: AppTextStyles.bodySmall.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              DataCell(
                driver.licenseExpiryStatus != null
                    ? ExpiryBadge(status: driver.licenseExpiryStatus!)
                    : const Text('—'),
              ),
              DataCell(
                VerificationBadge(status: driver.verificationStatus),
              ),
              DataCell(
                assigned != null
                    ? InkWell(
                        onTap: () => context.go('/vehicles/${assigned.id}'),
                        child: Text(
                          assigned.vehicleNumber,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    : const Text(
                        '—',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
              ),
              DataCell(
                PopupMenuButton<String>(
                  tooltip: 'Actions',
                  onSelected: (action) {
                    if (action == 'view') {
                      context.go('/drivers/${driver.id}');
                    } else if (action == 'edit') {
                      context.go('/drivers/${driver.id}/edit');
                    } else if (action == 'delete') {
                      _confirmDelete(driver);
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'view',
                      child: Row(
                        children: [
                          Icon(Icons.visibility_outlined, size: 18),
                          SizedBox(width: AppSpacing.s8),
                          Text('View Profile'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 18),
                          SizedBox(width: AppSpacing.s8),
                          Text('Edit Profile'),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline_rounded,
                              size: 18, color: AppColors.danger),
                          SizedBox(width: AppSpacing.s8),
                          Text('Delete',
                              style: TextStyle(color: AppColors.danger)),
                        ],
                      ),
                    ),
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

  Widget _buildMobileCards(BuildContext context, List<Driver> drivers) {
    return Column(
      children: drivers.map((driver) {
        return Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.s12),
          padding: const EdgeInsets.all(AppSpacing.s16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.border),
            boxShadow: AppShadows.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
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
                          style: AppTextStyles.h3,
                        ),
                        if (driver.phone != null)
                          Text(driver.phone!, style: AppTextStyles.bodySmall),
                      ],
                    ),
                  ),
                  VerificationBadge(status: driver.verificationStatus),
                ],
              ),
              const SizedBox(height: AppSpacing.s12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'License: ${driver.licenseNumber ?? "—"}',
                      style: AppTextStyles.label,
                    ),
                  ),
                  if (driver.licenseExpiryStatus != null)
                    ExpiryBadge(status: driver.licenseExpiryStatus!),
                ],
              ),
              const SizedBox(height: AppSpacing.s12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: () => context.go('/drivers/${driver.id}'),
                    icon: const Icon(Icons.visibility_outlined, size: 16),
                    label: const Text('View'),
                  ),
                  TextButton.icon(
                    onPressed: () => context.go('/drivers/${driver.id}/edit'),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit'),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: AppColors.danger,
                    ),
                    onPressed: () => _confirmDelete(driver),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
