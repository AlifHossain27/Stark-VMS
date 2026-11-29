import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/alert.dart';
import '../providers/alerts_provider.dart';
import '../providers/auth_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';
import '../widgets/app_shell.dart';
import '../widgets/badges.dart';
import '../widgets/document_link_button.dart';
import '../widgets/empty_state.dart';
import '../widgets/pager.dart';
import '../widgets/section_card.dart';
import '../widgets/skeletons.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: context.read<AlertsProvider>().searchQuery,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AlertsProvider>().fetchAlerts();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch(AlertsProvider provider) {
    _searchController.clear();
    provider.clearSearch();
  }

  void _openTarget(AlertItem alert) {
    final auth = context.read<AuthProvider>();
    if (auth.isDriver) {
      context.go(alert.isLicense ? '/driver/profile' : '/driver/vehicle');
      return;
    }

    final route = alert.targetRoute;
    if (route != null) {
      context.go(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AlertsProvider>();
    final isDesktop = MediaQuery.sizeOf(context).width >= 820;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        key: const Key('alerts-scroll-view'),
        controller: ShellScrollController.maybeOf(context),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppShell.maxContentWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppEntrance(child: _buildHero(provider)),
                const SizedBox(height: AppSpacing.lg),
                AppEntrance(index: 1, child: _buildFilters(provider)),
                const SizedBox(height: AppSpacing.lg),
                AppEntrance(index: 2, child: _buildResults(provider, isDesktop)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHero(AlertsProvider provider) {
    final compact = MediaQuery.sizeOf(context).width < 700;
    final total = provider.alertsPage.totalElements;
    final isDriver = context.watch<AuthProvider>().isDriver;

    return Container(
      key: const Key('alerts-hero'),
      width: double.infinity,
      padding: EdgeInsets.all(compact ? AppSpacing.s24 : AppSpacing.s32),
      decoration: BoxDecoration(
        gradient: AppColors.ctaGradient,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.card,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final identity = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.notifications_active_outlined,
                    size: AppSpacing.s16,
                    color: AppColors.onDarkSubtle,
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  Text(
                    isDriver ? 'MY COMPLIANCE' : 'FLEET OVERSIGHT',
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.onDarkSubtle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s12),
              Text(
                'Compliance Alerts',
                style: AppTextStyles.h1.copyWith(color: AppColors.white),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                isDriver
                    ? 'Track your license and your assigned vehicle’s documents in one queue.'
                    : 'Track expired and soon-expiring vehicle documents and driver licenses in one queue.',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.onDarkSubtle,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          );

          final actions = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s16,
                  vertical: AppSpacing.s12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.onDarkRaised,
                  borderRadius: BorderRadius.circular(AppRadius.input),
                  border: Border.all(color: AppColors.onDarkRaisedBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'CURRENT VIEW',
                      style: AppTextStyles.micro.copyWith(
                        color: AppColors.onDarkSubtle,
                      ),
                    ),
                    Text(
                      '$total ${total == 1 ? 'alert' : 'alerts'}',
                      style: AppTextStyles.labelLarge.copyWith(
                        color: AppColors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s12),
              IconButton(
                key: const Key('alerts-refresh'),
                tooltip: 'Refresh alerts',
                onPressed: provider.fetchAlerts,
                icon: const Icon(Icons.refresh_rounded, color: AppColors.white),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.onDarkRaised,
                  side: const BorderSide(color: AppColors.onDarkRaisedBorder),
                ),
              ),
            ],
          );

          if (constraints.maxWidth < 720) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                identity,
                const SizedBox(height: AppSpacing.s24),
                actions,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: identity),
              const SizedBox(width: AppSpacing.s24),
              actions,
            ],
          );
        },
      ),
    );
  }

  Widget _buildFilters(AlertsProvider provider) {
    return SectionCard(
      key: const Key('alerts-filters'),
      icon: Icons.tune_rounded,
      title: 'Refine alerts',
      helperText: 'Filters are applied by the server; paging resets when they change.',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 760;
          final searchField = TextField(
            key: const Key('alerts-search-field'),
            controller: _searchController,
            onChanged: provider.setSearchQuery,
            decoration: InputDecoration(
              labelText: 'Search alerts',
              hintText: 'Document, driver, license or vehicle number',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: provider.searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () => _clearSearch(provider),
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          );

          final statusFilters = Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              _buildFilterChip(
                key: const Key('alerts-status-expired'),
                label: 'Expired',
                icon: Icons.error_outline_rounded,
                selected: provider.status == 'EXPIRED',
                onTap: () => provider.setStatus('EXPIRED'),
              ),
              _buildFilterChip(
                key: const Key('alerts-status-expiring'),
                label: 'Expiring soon',
                icon: Icons.schedule_rounded,
                selected: provider.status == 'EXPIRING_SOON',
                onTap: () => provider.setStatus('EXPIRING_SOON'),
              ),
            ],
          );

          final typeFilters = Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              _buildFilterChip(
                key: const Key('alerts-type-all'),
                label: 'All alerts',
                icon: Icons.layers_outlined,
                selected: provider.type == AlertsProvider.typeAll,
                onTap: () => provider.setType(AlertsProvider.typeAll),
              ),
              _buildFilterChip(
                key: const Key('alerts-type-document'),
                label: 'Documents',
                icon: Icons.description_outlined,
                selected: provider.type == 'DOCUMENT',
                onTap: () => provider.setType('DOCUMENT'),
              ),
              _buildFilterChip(
                key: const Key('alerts-type-driver-license'),
                label: 'Driver licenses',
                icon: Icons.badge_outlined,
                selected: provider.type == 'DRIVER_LICENSE',
                onTap: () => provider.setType('DRIVER_LICENSE'),
              ),
            ],
          );

          if (narrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                searchField,
                const SizedBox(height: AppSpacing.s16),
                Text('Expiry window', style: AppTextStyles.label),
                const SizedBox(height: AppSpacing.s8),
                statusFilters,
                const SizedBox(height: AppSpacing.s16),
                Text('Alert source', style: AppTextStyles.label),
                const SizedBox(height: AppSpacing.s8),
                typeFilters,
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: searchField),
                  const SizedBox(width: AppSpacing.s16),
                  SizedBox(width: 220, child: statusFilters),
                ],
              ),
              const SizedBox(height: AppSpacing.s16),
              typeFilters,
            ],
          );
        },
      ),
    );
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return FilterChip(
      key: key,
      avatar: Icon(
        icon,
        size: AppSpacing.s16,
        color: selected ? AppColors.primary : AppColors.textSecondary,
      ),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.primaryTint,
      side: BorderSide(
        color: selected ? AppColors.primaryTintBorder : AppColors.border,
      ),
      labelStyle: AppTextStyles.labelLarge.copyWith(
        color: selected ? AppColors.primary : AppColors.textSecondary,
      ),
    );
  }

  Widget _buildResults(AlertsProvider provider, bool isDesktop) {
    return SectionCard(
      key: const Key('alerts-results'),
      icon: Icons.fact_check_outlined,
      title: 'Alert queue',
      helperText: provider.status == 'EXPIRED'
          ? 'Expired items need immediate renewal or replacement.'
          : 'These items expire within the configured warning window.',
      trailing: provider.isLoading
          ? null
          : Text(
              '${provider.alertsPage.totalElements} total',
              style: AppTextStyles.label,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (provider.errorMessage != null) _buildErrorBanner(provider),
          if (provider.isLoading)
            const SkeletonTableRows(rows: 6)
          else if (provider.alerts.isEmpty)
            _buildEmptyState(provider)
          else
            isDesktop
                ? _buildDesktopTable(provider.alerts, provider)
                : _buildMobileCards(provider.alerts, provider),
          if (!provider.isLoading && provider.alertsPage.totalElements > 0) ...[
            const SizedBox(height: AppSpacing.lg),
            Pager(
              page: provider.page,
              size: provider.size,
              totalElements: provider.alertsPage.totalElements,
              totalPages: provider.alertsPage.totalPages,
              first: provider.alertsPage.first,
              last: provider.alertsPage.last,
              onPageChanged: provider.setPage,
              onSizeChanged: provider.setPageSize,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildErrorBanner(AlertsProvider provider) {
    return Container(
      key: const Key('alerts-error'),
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.dangerTint,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.danger),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.danger),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              provider.errorMessage!,
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.danger),
            ),
          ),
          IconButton(
            tooltip: 'Retry',
            onPressed: provider.fetchAlerts,
            icon: const Icon(Icons.refresh_rounded, color: AppColors.danger),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(AlertsProvider provider) {
    final hasCriteria = provider.searchQuery.isNotEmpty ||
        provider.type != AlertsProvider.typeAll;
    return EmptyState(
      icon: provider.status == 'EXPIRED'
          ? Icons.verified_user_outlined
          : Icons.event_available_outlined,
      title: provider.status == 'EXPIRED'
          ? 'No expired items'
          : 'Nothing expiring soon',
      message: provider.status == 'EXPIRED'
          ? 'Vehicle documents and driver licenses are currently up to date.'
          : 'There are no expiries inside the configured warning window.',
      actionLabel: hasCriteria ? 'Clear filters' : null,
      actionIcon: Icons.filter_alt_off_outlined,
      onAction: hasCriteria
          ? () {
              _searchController.clear();
              provider.clearSearch();
              provider.setType(AlertsProvider.typeAll);
            }
          : null,
    );
  }

  Widget _buildDesktopTable(List<AlertItem> alerts, AlertsProvider provider) {
    const minTableWidth = 820.0;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tableWidth = constraints.maxWidth < minTableWidth
              ? minTableWidth
              : constraints.maxWidth;

          return SingleChildScrollView(
            key: const Key('alerts-table-viewport'),
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              key: const Key('alerts-desktop-table'),
              width: tableWidth,
              child: Table(
                columnWidths: const {
                  0: FlexColumnWidth(2.6),
                  1: FlexColumnWidth(2.2),
                  2: FlexColumnWidth(2.0),
                  3: IntrinsicColumnWidth(),
                },
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                children: [
                  TableRow(
                    decoration: const BoxDecoration(
                      color: AppColors.background,
                      border: Border(bottom: BorderSide(color: AppColors.border)),
                    ),
                    children: [
                      _headerCell('ALERT'),
                      _headerCell('DETAILS'),
                      _headerCell('EXPIRY'),
                      _headerCell('ACTIONS', alignRight: true),
                    ],
                  ),
                  for (var i = 0; i < alerts.length; i++)
                    TableRow(
                      key: ValueKey('alert-row-${alerts[i].id}'),
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: AppColors.border)),
                      ),
                      children: [
                        _buildAlertCell(alerts[i]),
                        _buildDetailsCell(alerts[i], i),
                        _buildExpiryCell(alerts[i]),
                        _buildActionsCell(alerts[i], i),
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _headerCell(String label, {bool alignRight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s12,
      ),
      child: Text(
        label,
        textAlign: alignRight ? TextAlign.right : TextAlign.left,
        style: AppTextStyles.label.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _buildAlertCell(AlertItem alert) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s12,
      ),
      child: Row(
        children: [
          Container(
            width: AppSpacing.s32,
            height: AppSpacing.s32,
            decoration: BoxDecoration(
              color: alert.isLicense
                  ? AppColors.successTint
                  : AppColors.primaryTint,
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: Icon(
              alert.isLicense ? Icons.badge_outlined : Icons.description_outlined,
              size: AppSpacing.s16,
              color: alert.isLicense ? AppColors.success : AppColors.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alert.title,
                  style: AppTextStyles.labelLarge.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  alert.kindLabel,
                  style: AppTextStyles.micro.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsCell(AlertItem alert, int index) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(alert.detailLabel, style: AppTextStyles.bodySmall),
          const SizedBox(height: AppSpacing.s4),
          InkWell(
            key: Key('alert-target-$index'),
            onTap: () => _openTarget(alert),
            child: Text(
              alert.targetLabel,
              style: AppTextStyles.label.copyWith(color: AppColors.primary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (alert.isLicense && alert.verificationStatus != null) ...[
            const SizedBox(height: AppSpacing.s4),
            VerificationBadge(status: alert.verificationStatus!),
          ],
        ],
      ),
    );
  }

  Widget _buildExpiryCell(AlertItem alert) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s12,
      ),
      child: Wrap(
        spacing: AppSpacing.s8,
        runSpacing: AppSpacing.s4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ExpiryBadge(status: alert.expiryStatus),
          Text(alert.expiryDate, style: AppTextStyles.bodySmall),
        ],
      ),
    );
  }

  Widget _buildActionsCell(AlertItem alert, int index) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s12,
        vertical: AppSpacing.s8,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (alert.hasFile)
            IconButton(
              key: Key('alert-open-file-$index'),
              tooltip: alert.isLicense ? 'View license' : 'View document',
              onPressed: () => DocumentLinkButton.open(context, alert.fileUrl),
              icon: const Icon(Icons.open_in_new_rounded),
            ),
          IconButton(
            key: Key('alert-open-target-$index'),
            tooltip: alert.isLicense ? 'Open driver' : 'Open vehicle',
            onPressed: () => _openTarget(alert),
            icon: const Icon(Icons.arrow_forward_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileCards(List<AlertItem> alerts, AlertsProvider provider) {
    return Column(
      children: [
        for (var i = 0; i < alerts.length; i++)
          Container(
            key: Key('alert-card-${alerts[i].id}'),
            margin: EdgeInsets.only(
              bottom: i == alerts.length - 1 ? 0 : AppSpacing.s12,
            ),
            padding: const EdgeInsets.all(AppSpacing.s16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            alerts[i].title,
                            style: AppTextStyles.labelLarge.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.s4),
                          Text(
                            alerts[i].kindLabel,
                            style: AppTextStyles.micro.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ExpiryBadge(status: alerts[i].expiryStatus),
                  ],
                ),
                const SizedBox(height: AppSpacing.s12),
                Wrap(
                  spacing: AppSpacing.s12,
                  runSpacing: AppSpacing.s4,
                  children: [
                    Text(alerts[i].detailLabel, style: AppTextStyles.bodySmall),
                    Text(
                      'Expires: ${alerts[i].expiryDate}',
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s8),
                InkWell(
                  key: Key('alert-target-$i'),
                  onTap: () => _openTarget(alerts[i]),
                  child: Text(
                    alerts[i].targetLabel,
                    style: AppTextStyles.label.copyWith(color: AppColors.primary),
                  ),
                ),
                if (alerts[i].isLicense && alerts[i].verificationStatus != null) ...[
                  const SizedBox(height: AppSpacing.s8),
                  VerificationBadge(status: alerts[i].verificationStatus!),
                ],
                const SizedBox(height: AppSpacing.s12),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpacing.s8,
                  children: [
                    if (alerts[i].hasFile)
                      DocumentLinkButton(
                        key: Key('alert-open-file-$i'),
                        url: alerts[i].fileUrl,
                        label: alerts[i].isLicense ? 'View license' : 'Open file',
                      ),
                    TextButton.icon(
                      key: Key('alert-open-target-$i'),
                      onPressed: () => _openTarget(alerts[i]),
                      icon: const Icon(Icons.arrow_forward_rounded, size: AppSpacing.s16),
                      label: Text(alerts[i].isLicense ? 'Driver' : 'Vehicle'),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
