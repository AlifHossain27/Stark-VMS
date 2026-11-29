import 'package:flutter/material.dart';

enum AppRole {
  admin,
  user,
  driver;

  static AppRole? fromString(String? role) {
    if (role == null) return null;
    switch (role.trim().toUpperCase()) {
      case 'ADMIN':
        return AppRole.admin;
      case 'DRIVER':
        return AppRole.driver;
      case 'USER':
        return AppRole.user;
      default:
        return null;
    }
  }
}

class NavItem {
  final String route;
  final String label;
  final IconData icon;
  final bool showPendingBadge;

  const NavItem({
    required this.route,
    required this.label,
    required this.icon,
    this.showPendingBadge = false,
  });
}

class RedirectDecision {
  final String? location;
  final String? deniedMessage;

  const RedirectDecision({this.location, this.deniedMessage});
}

/// Single source of truth for route permissions, redirects, and role-based
/// navigation items.
class AccessControl {
  AccessControl._();

  static final RegExp _vehicleDetailPattern = RegExp(r'^/vehicles/\d+$');
  static final RegExp _vehicleEditPattern = RegExp(r'^/vehicles/\d+/edit$');
  static final RegExp _driverDetailPattern = RegExp(r'^/drivers/\d+$');
  static final RegExp _driverEditPattern = RegExp(r'^/drivers/\d+/edit$');

  static bool isPublicRoute(String location) {
    return location == '/' || location == '/login' || location == '/register';
  }

  static bool isGuestOnlyRoute(String location) {
    return location == '/login' || location == '/register';
  }

  static String defaultHomeForRole(String? roleString) {
    final role = AppRole.fromString(roleString);
    switch (role) {
      case AppRole.driver:
        return '/driver/profile';
      case AppRole.user:
        return '/vehicles';
      case AppRole.admin:
      case null:
        return '/dashboard';
    }
  }

  static bool canAccess(String? roleString, String location) {
    // Strip query parameters if full URI was passed.
    final path = Uri.tryParse(location)?.path ?? location;

    if (isPublicRoute(path)) return true;

    final role = AppRole.fromString(roleString);
    if (role == null) return false;

    // DRIVER routes
    if (path == '/driver/profile' || path == '/driver/vehicle') {
      return role == AppRole.driver;
    }

    // Dashboard is ADMIN-only; compliance alerts are ADMIN and DRIVER.
    if (path == '/dashboard') {
      return role == AppRole.admin;
    }
    if (path == '/alerts') {
      return role == AppRole.admin || role == AppRole.driver;
    }

    // Vehicle routes shared by ADMIN and USER
    if (path == '/vehicles' || _vehicleDetailPattern.hasMatch(path)) {
      return role == AppRole.admin || role == AppRole.user;
    }

    // ADMIN only routes
    if (path == '/vehicles/new' || _vehicleEditPattern.hasMatch(path)) {
      return role == AppRole.admin;
    }

    if (path == '/drivers' ||
        path == '/drivers/new' ||
        _driverDetailPattern.hasMatch(path) ||
        _driverEditPattern.hasMatch(path)) {
      return role == AppRole.admin;
    }

    return false;
  }

  static RedirectDecision evaluateRedirect({
    required bool isAuthenticated,
    required String? role,
    required String matchedLocation,
    required String fullUri,
  }) {
    if (!isAuthenticated) {
      if (isPublicRoute(matchedLocation)) {
        return const RedirectDecision();
      }
      final from = Uri.encodeComponent(fullUri);
      return RedirectDecision(location: '/login?from=$from');
    }

    if (isGuestOnlyRoute(matchedLocation)) {
      return RedirectDecision(location: defaultHomeForRole(role));
    }

    if (!canAccess(role, matchedLocation)) {
      final appRole = AppRole.fromString(role);
      if (appRole == AppRole.user) {
        return const RedirectDecision(
          location: '/vehicles',
          deniedMessage: 'You do not have permission to access that page.',
        );
      }
      return RedirectDecision(location: defaultHomeForRole(role));
    }

    return const RedirectDecision();
  }

  static List<NavItem> navItemsForRole(
    String? roleString, {
    bool hasAssignedVehicle = false,
  }) {
    final role = AppRole.fromString(roleString);
    switch (role) {
      case AppRole.admin:
        return const [
          NavItem(
            route: '/dashboard',
            label: 'Dashboard',
            icon: Icons.dashboard_outlined,
          ),
          NavItem(
            route: '/vehicles',
            label: 'Vehicles',
            icon: Icons.directions_car_outlined,
          ),
          NavItem(
            route: '/drivers',
            label: 'Drivers',
            icon: Icons.badge_outlined,
            showPendingBadge: true,
          ),
          NavItem(
            route: '/alerts',
            label: 'Compliance alerts',
            icon: Icons.notifications_active_outlined,
          ),
        ];
      case AppRole.user:
        return const [
          NavItem(
            route: '/vehicles',
            label: 'Vehicles',
            icon: Icons.directions_car_outlined,
          ),
        ];
      case AppRole.driver:
        return [
          const NavItem(
            route: '/driver/profile',
            label: 'My profile',
            icon: Icons.person_outline_rounded,
          ),
          if (hasAssignedVehicle)
            const NavItem(
              route: '/driver/vehicle',
              label: 'My vehicle',
              icon: Icons.directions_car_outlined,
            ),
          const NavItem(
            route: '/alerts',
            label: 'Compliance alerts',
            icon: Icons.notifications_active_outlined,
          ),
        ];
      case null:
        return const [];
    }
  }
}
