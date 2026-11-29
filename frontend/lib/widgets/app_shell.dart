import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/alert_counts.dart';
import '../providers/alerts_provider.dart';
import '../providers/auth_provider.dart';
import '../router/access.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';
import 'app_avatar.dart';
import 'badges.dart';

class AppShell extends StatelessWidget {
  /// Content is visually centred at this width. Anything outside it is a
  /// gutter; wheel events there are forwarded to the page's primary scroller.
  static const double maxContentWidth = 1280;

  final Widget child;
  final String currentLocation;

  const AppShell({
    super.key,
    required this.child,
    required this.currentLocation,
  });

  String _getPageTitle() {
    if (currentLocation.startsWith('/dashboard')) return 'Fleet Dashboard';
    if (currentLocation == '/vehicles/new') return 'Register Vehicle';
    if (RegExp(r'^/vehicles/\d+/edit$').hasMatch(currentLocation)) {
      return 'Edit Vehicle';
    }
    if (RegExp(r'^/vehicles/\d+$').hasMatch(currentLocation)) {
      return 'Vehicle Details';
    }
    if (currentLocation.startsWith('/vehicles')) return 'Vehicles Directory';
    if (currentLocation == '/alerts') return 'Compliance Alerts';
    if (currentLocation == '/drivers/new') return 'Add Driver';
    if (RegExp(r'^/drivers/\d+/edit$').hasMatch(currentLocation)) {
      return 'Edit Driver';
    }
    if (RegExp(r'^/drivers/\d+$').hasMatch(currentLocation)) {
      return 'Driver Profile';
    }
    if (currentLocation.startsWith('/drivers')) return 'Drivers';
    if (currentLocation == '/driver/profile') return 'My Profile';
    if (currentLocation == '/driver/vehicle') return 'My Vehicle';
    return 'Stark Fleet Management';
  }

  List<_BreadcrumbItem> _getBreadcrumbs() {
    if (currentLocation == '/vehicles/new') {
      return const [
        _BreadcrumbItem('Vehicles', '/vehicles'),
        _BreadcrumbItem('Register Vehicle', null),
      ];
    }
    if (RegExp(r'^/vehicles/\d+/edit$').hasMatch(currentLocation)) {
      final id = currentLocation.split('/')[2];
      return [
        const _BreadcrumbItem('Vehicles', '/vehicles'),
        _BreadcrumbItem('Vehicle #$id', '/vehicles/$id'),
        const _BreadcrumbItem('Edit', null),
      ];
    }
    if (RegExp(r'^/vehicles/\d+$').hasMatch(currentLocation)) {
      final id = currentLocation.split('/')[2];
      return [
        const _BreadcrumbItem('Vehicles', '/vehicles'),
        _BreadcrumbItem('Vehicle #$id', null),
      ];
    }
    if (currentLocation == '/drivers/new') {
      return const [
        _BreadcrumbItem('Drivers', '/drivers'),
        _BreadcrumbItem('Add Driver', null),
      ];
    }
    if (RegExp(r'^/drivers/\d+/edit$').hasMatch(currentLocation)) {
      final id = currentLocation.split('/')[2];
      return [
        const _BreadcrumbItem('Drivers', '/drivers'),
        _BreadcrumbItem('Driver #$id', '/drivers/$id'),
        const _BreadcrumbItem('Edit', null),
      ];
    }
    if (RegExp(r'^/drivers/\d+$').hasMatch(currentLocation)) {
      final id = currentLocation.split('/')[2];
      return [
        const _BreadcrumbItem('Drivers', '/drivers'),
        _BreadcrumbItem('Driver #$id', null),
      ];
    }
    return const [];
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 1024;
    final pageTitle = _getPageTitle();
    final breadcrumbs = _getBreadcrumbs();
    final auth = context.watch<AuthProvider>();
    final alertsProvider = context.watch<AlertsProvider>();
    if ((auth.isAdmin || auth.isDriver) && auth.user != null) {
      alertsProvider.ensureCountsFor(auth.user!.id.toString());
    } else {
      alertsProvider.clearCounts();
    }

    if (isDesktop) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Row(
          children: [
            SizedBox(
              width: 260,
              child: _buildSidebar(context, auth, alertsProvider.counts),
            ),
            const VerticalDivider(
              width: 1,
              thickness: 1,
              color: AppColors.border,
            ),
            Expanded(
              child: Column(
                children: [
                  _buildDesktopTopBar(context, pageTitle, breadcrumbs, auth),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: AppColors.border,
                  ),
                  _buildStatusBanners(context, auth),
                  Expanded(child: _ShellContentArea(child: child)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(pageTitle),
        actions: [
          _buildUserMenu(context, auth, isCompact: true),
          const SizedBox(width: AppSpacing.s8),
        ],
      ),
      drawer: Drawer(
        child: _buildSidebar(
          context,
          auth,
          alertsProvider.counts,
          isDrawer: true,
        ),
      ),
      body: Column(
        children: [
          _buildStatusBanners(context, auth),
          Expanded(child: _ShellContentArea(child: child)),
        ],
      ),
    );
  }

  Widget _buildStatusBanners(BuildContext context, AuthProvider auth) {
    final wakingUp = auth.isServerWakingUp;
    final banner = auth.bannerMessage;

    if (!wakingUp && banner == null) {
      return const SizedBox.shrink();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (wakingUp)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s24,
              vertical: AppSpacing.s8,
            ),
            color: AppColors.primaryTint,
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: AppSpacing.s12),
                Text(
                  'The server is waking up, please wait...',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        if (banner != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s24,
              vertical: AppSpacing.s8,
            ),
            decoration: BoxDecoration(
              color: auth.bannerIsError
                  ? AppColors.surface
                  : AppColors.primaryTint,
              border: auth.bannerIsError
                  ? const Border(bottom: BorderSide(color: AppColors.danger))
                  : null,
            ),
            child: Row(
              children: [
                Icon(
                  auth.bannerIsError
                      ? Icons.error_outline_rounded
                      : Icons.info_outline_rounded,
                  size: 16,
                  color: auth.bannerIsError
                      ? AppColors.danger
                      : AppColors.primary,
                ),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: Text(
                    banner,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: auth.bannerIsError
                          ? AppColors.danger
                          : AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Dismiss',
                  icon: const Icon(Icons.close_rounded, size: 16),
                  onPressed: auth.clearBannerMessage,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildDesktopTopBar(
    BuildContext context,
    String pageTitle,
    List<_BreadcrumbItem> breadcrumbs,
    AuthProvider auth,
  ) {
    return Container(
      height: 68,
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s24),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (breadcrumbs.isNotEmpty)
                  Row(
                    children: [
                      for (int i = 0; i < breadcrumbs.length; i++) ...[
                        if (i > 0)
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: AppSpacing.s4,
                            ),
                            child: Icon(
                              Icons.chevron_right_rounded,
                              size: 14,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        if (breadcrumbs[i].route != null)
                          InkWell(
                            onTap: () => context.go(breadcrumbs[i].route!),
                            child: Text(
                              breadcrumbs[i].label,
                              style: AppTextStyles.label.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                          )
                        else
                          Text(
                            breadcrumbs[i].label,
                            style: AppTextStyles.label,
                          ),
                      ],
                    ],
                  ),
                Text(pageTitle, style: AppTextStyles.h2),
              ],
            ),
          ),
          _buildUserMenu(context, auth, isCompact: false),
        ],
      ),
    );
  }

  Widget _buildUserMenu(
    BuildContext context,
    AuthProvider auth, {
    required bool isCompact,
  }) {
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();

    return PopupMenuButton<String>(
      tooltip: 'Account menu',
      offset: const Offset(0, 48),
      onSelected: (value) async {
        if (value == 'logout') {
          await auth.logout();
          if (context.mounted) {
            context.go('/');
          }
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.fullName,
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(user.email, style: AppTextStyles.bodySmall),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          value: 'logout',
          child: Row(
            children: [
              Icon(Icons.logout_rounded, size: 18, color: AppColors.danger),
              SizedBox(width: AppSpacing.s8),
              Text('Logout', style: TextStyle(color: AppColors.danger)),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s8,
          vertical: AppSpacing.s4,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.input),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppAvatar(
              name: user.fullName,
              size: AvatarSize.small,
              onDark: isCompact,
            ),
            if (!isCompact) ...[
              const SizedBox(width: AppSpacing.s8),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.fullName,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: AppSpacing.s8),
              RoleBadge(role: user.role),
              const SizedBox(width: AppSpacing.s4),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: AppColors.textSecondary,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSidebar(
    BuildContext context,
    AuthProvider auth,
    AlertCounts alertCounts, {
    bool isDrawer = false,
  }) {
    final user = auth.user;
    final navItems = AccessControl.navItemsForRole(
      user?.role,
      hasAssignedVehicle: auth.hasAssignedVehicle,
    );

    int activeIndex = -1;
    for (int i = 0; i < navItems.length; i++) {
      final route = navItems[i].route;
      if (currentLocation == route || currentLocation.startsWith('$route/')) {
        activeIndex = i;
        break;
      }
    }

    const double itemHeight = 48;
    const double itemGap = 6;

    return Container(
      color: AppColors.deepBlue,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Wordmark
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s24,
                AppSpacing.s24,
                AppSpacing.s24,
                AppSpacing.s24,
              ),
              child: InkWell(
                onTap: () {
                  if (isDrawer) Navigator.of(context).pop();
                  context.go('/');
                },
                borderRadius: BorderRadius.circular(AppRadius.input),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.s8),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(AppRadius.input),
                      ),
                      child: const Icon(
                        Icons.directions_car_filled,
                        color: AppColors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: Text(
                        'STARK VMS',
                        style: AppTextStyles.h3.copyWith(
                          color: AppColors.white,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.1,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.onDarkBorder),
            const SizedBox(height: AppSpacing.s16),

            // Nav items with sliding Corporate Blue pill
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s12),
                child: SizedBox(
                  height: navItems.length * (itemHeight + itemGap),
                  child: Stack(
                    children: [
                      if (activeIndex >= 0)
                        AnimatedPositioned(
                          duration: Motion.effectiveDuration(
                            context,
                            Motion.base,
                          ),
                          curve: Motion.stateCurve,
                          top: activeIndex * (itemHeight + itemGap),
                          left: 0,
                          right: 0,
                          height: itemHeight,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(
                                AppRadius.input,
                              ),
                            ),
                          ),
                        ),
                      Column(
                        children: [
                          for (int i = 0; i < navItems.length; i++) ...[
                            _SidebarNavRow(
                              item: navItems[i],
                              isSelected: i == activeIndex,
                              height: itemHeight,
                              pendingCount: navItems[i].showPendingBadge
                                  ? auth.pendingDriversCount
                                  : 0,
                              alertCounts: navItems[i].route == '/alerts'
                                  ? alertCounts
                                  : null,
                              onTap: () {
                                if (isDrawer) Navigator.of(context).pop();
                                context.go(navItems[i].route);
                              },
                            ),
                            const SizedBox(height: itemGap),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Bottom User Card
            if (user != null)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.s12),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.s12),
                  decoration: BoxDecoration(
                    color: AppColors.onDarkRaised,
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    border: Border.all(color: AppColors.onDarkRaisedBorder),
                  ),
                  child: Row(
                    children: [
                      AppAvatar(
                        name: user.fullName,
                        size: AvatarSize.small,
                        onDark: true,
                      ),
                      const SizedBox(width: AppSpacing.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.fullName,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.white,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: AppSpacing.s4),
                            RoleBadge(role: user.role, onDark: true),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Logout',
                        onPressed: () async {
                          if (isDrawer) Navigator.of(context).pop();
                          await auth.logout();
                          if (context.mounted) {
                            context.go('/');
                          }
                        },
                        icon: const Icon(
                          Icons.logout_rounded,
                          size: 18,
                          color: AppColors.onDarkSubtle,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Scroll controller shared between the shell's gutter handling and the page
/// scroll view. Pages opt in by passing [maybeOf] to their scroll view.
class ShellScrollController extends InheritedNotifier<ScrollController> {
  const ShellScrollController({
    super.key,
    required ScrollController controller,
    required super.child,
  }) : super(notifier: controller);

  static ScrollController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ShellScrollController>()
      ?.notifier;
}

/// Lets the shell draw the scrollbar for pages that opt into
/// [ShellScrollController], so it can sit at the viewport's right edge.
/// Other scroll views keep Flutter's normal scrollbar behaviour.
class _ShellScrollBehavior extends ScrollBehavior {
  const _ShellScrollBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final shellController = ShellScrollController.maybeOf(context);
    if (shellController != null &&
        identical(shellController, details.controller)) {
      return child;
    }
    return super.buildScrollbar(context, child, details);
  }
}

/// Wraps the shell's page area so mouse-wheel/trackpad scrolling also works
/// in the empty gutters beside the centred 1280px content.
class _ShellContentArea extends StatefulWidget {
  final Widget child;

  const _ShellContentArea({required this.child});

  @override
  State<_ShellContentArea> createState() => _ShellContentAreaState();
}

/// The shell controller is shared by every page that opts into shell
/// scrolling. Route transitions can briefly leave two pages mounted, so the
/// controller hands attachment to the newest page instead of allowing two
/// positions at once (which Scrollbar rejects).
class _ShellPageScrollController extends ScrollController {
  @override
  void attach(ScrollPosition position) {
    if (positions.any((attached) => identical(attached, position))) {
      return;
    }
    for (final attached in List<ScrollPosition>.from(positions)) {
      super.detach(attached);
    }
    super.attach(position);
  }

  @override
  void detach(ScrollPosition position) {
    // A page that lost the handoff may still call detach when it is disposed.
    if (positions.any((attached) => identical(attached, position))) {
      super.detach(position);
    }
  }
}

class _ShellContentAreaState extends State<_ShellContentArea> {
  final ScrollController _scrollController = _ShellPageScrollController();
  final GlobalKey _listenerKey = GlobalKey();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;

    final renderObject = _listenerKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;

    final width = renderObject.size.width;
    final childWidth = width < AppShell.maxContentWidth
        ? width
        : AppShell.maxContentWidth;
    final gutter = (width - childWidth) / 2;
    final localX = renderObject.globalToLocal(event.position).dx;

    // Events over the content are handled by the scroll view itself.
    if (localX < gutter || localX > width - gutter) {
      _scrollBy(event.scrollDelta.dy);
    }
  }

  void _scrollBy(double delta) {
    if (!_scrollController.hasClients) return;

    final position = _scrollController.position;
    final target = (position.pixels + delta)
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    position.jumpTo(target);
  }

  @override
  Widget build(BuildContext context) {
    return RawScrollbar(
      key: const Key('app-shell-scrollbar'),
      controller: _scrollController,
      padding: EdgeInsets.zero,
      thumbColor: AppColors.textSecondary.withValues(alpha: 0.5),
      trackColor: AppColors.border.withValues(alpha: 0.6),
      child: Listener(
        key: _listenerKey,
        behavior: HitTestBehavior.translucent,
        onPointerSignal: _handlePointerSignal,
        child: ScrollConfiguration(
          behavior: const _ShellScrollBehavior(),
          child: ShellScrollController(
            controller: _scrollController,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppShell.maxContentWidth,
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarNavRow extends StatelessWidget {
  final NavItem item;
  final bool isSelected;
  final double height;
  final int pendingCount;
  final AlertCounts? alertCounts;
  final VoidCallback onTap;

  const _SidebarNavRow({
    required this.item,
    required this.isSelected,
    required this.height,
    required this.pendingCount,
    required this.alertCounts,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = isSelected ? AppColors.white : AppColors.onDarkSubtle;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.input),
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
          child: Row(
            children: [
              Icon(item.icon, size: 20, color: fg),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Text(
                  item.label,
                  style: AppTextStyles.button.copyWith(
                    color: fg,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (pendingCount > 0)
                _countBadge(
                  count: pendingCount,
                  semanticLabel: '$pendingCount pending drivers',
                  background: isSelected ? AppColors.white : AppColors.primary,
                  foreground: isSelected ? AppColors.primary : AppColors.white,
                ),
              if (alertCounts != null && alertCounts!.expiringSoon > 0) ...[
                const SizedBox(width: AppSpacing.s4),
                _countBadge(
                  count: alertCounts!.expiringSoon,
                  semanticLabel: '${alertCounts!.expiringSoon} expiring soon',
                  background: AppColors.warningTint,
                  foreground: AppColors.warning,
                ),
              ],
              if (alertCounts != null && alertCounts!.expired > 0) ...[
                const SizedBox(width: AppSpacing.s4),
                _countBadge(
                  count: alertCounts!.expired,
                  semanticLabel: '${alertCounts!.expired} expired',
                  background: AppColors.surface,
                  foreground: AppColors.danger,
                  border: AppColors.dangerTint,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _countBadge({
    required int count,
    required String semanticLabel,
    required Color background,
    required Color foreground,
    Color? border,
  }) {
    return Semantics(
      label: semanticLabel,
      child: Container(
        key: Key(semanticLabel),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s8,
          vertical: AppSpacing.s4,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppRadius.input),
          border: border == null ? null : Border.all(color: border),
        ),
        child: Text(
          '$count',
          style: AppTextStyles.micro.copyWith(
            color: foreground,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _BreadcrumbItem {
  final String label;
  final String? route;

  const _BreadcrumbItem(this.label, this.route);
}
