import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/router/access.dart';

void main() {
  group('AccessControl route permissions', () {
    final cases = <({String? role, String route, bool expected})>[
      // Public routes
      (role: null, route: '/', expected: true),
      (role: null, route: '/login', expected: true),
      (role: null, route: '/register', expected: true),
      (role: null, route: '/dashboard', expected: false),
      (role: null, route: '/vehicles', expected: false),
      (role: null, route: '/driver/profile', expected: false),

      // USER role
      (role: 'USER', route: '/', expected: true),
      (role: 'USER', route: '/dashboard', expected: false),
      (role: 'USER', route: '/vehicles', expected: true),
      (role: 'USER', route: '/vehicles/12', expected: true),
      (role: 'USER', route: '/alerts', expected: false),
      (role: 'USER', route: '/vehicles/new', expected: false),
      (role: 'USER', route: '/vehicles/12/edit', expected: false),
      (role: 'USER', route: '/drivers', expected: false),
      (role: 'USER', route: '/drivers/new', expected: false),
      (role: 'USER', route: '/drivers/5', expected: false),
      (role: 'USER', route: '/drivers/5/edit', expected: false),
      (role: 'USER', route: '/driver/profile', expected: false),
      (role: 'USER', route: '/driver/vehicle', expected: false),

      // DRIVER role
      (role: 'DRIVER', route: '/', expected: true),
      (role: 'DRIVER', route: '/driver/profile', expected: true),
      (role: 'DRIVER', route: '/driver/vehicle', expected: true),
      (role: 'DRIVER', route: '/dashboard', expected: false),
      (role: 'DRIVER', route: '/vehicles', expected: false),
      (role: 'DRIVER', route: '/vehicles/1', expected: false),
      (role: 'DRIVER', route: '/vehicles/1/edit', expected: false),
      (role: 'DRIVER', route: '/alerts', expected: true),
      (role: 'DRIVER', route: '/drivers', expected: false),

      // ADMIN role
      (role: 'ADMIN', route: '/', expected: true),
      (role: 'ADMIN', route: '/dashboard', expected: true),
      (role: 'ADMIN', route: '/vehicles', expected: true),
      (role: 'ADMIN', route: '/vehicles/new', expected: true),
      (role: 'ADMIN', route: '/vehicles/12', expected: true),
      (role: 'ADMIN', route: '/vehicles/12/edit', expected: true),
      (role: 'ADMIN', route: '/alerts', expected: true),
      (role: 'ADMIN', route: '/drivers', expected: true),
      (role: 'ADMIN', route: '/drivers/new', expected: true),
      (role: 'ADMIN', route: '/drivers/5', expected: true),
      (role: 'ADMIN', route: '/drivers/5/edit', expected: true),
      (role: 'ADMIN', route: '/driver/profile', expected: false),
      (role: 'ADMIN', route: '/driver/vehicle', expected: false),
    ];

    for (final c in cases) {
      test('role=${c.role} route=${c.route} -> ${c.expected}', () {
        expect(AccessControl.canAccess(c.role, c.route), c.expected);
      });
    }
  });

  group('AccessControl redirects', () {
    test('unauthenticated on private route redirects to /login with from', () {
      final decision = AccessControl.evaluateRedirect(
        isAuthenticated: false,
        role: null,
        matchedLocation: '/vehicles/5',
        fullUri: '/vehicles/5',
      );
      expect(decision.location, '/login?from=%2Fvehicles%2F5');
    });

    test('authenticated USER on /drivers redirects to /vehicles with denied message', () {
      final decision = AccessControl.evaluateRedirect(
        isAuthenticated: true,
        role: 'USER',
        matchedLocation: '/drivers',
        fullUri: '/drivers',
      );
      expect(decision.location, '/vehicles');
      expect(decision.deniedMessage, isNotNull);
    });

    for (final route in const ['/dashboard', '/alerts', '/vehicles/new']) {
      test('authenticated USER on $route redirects to /vehicles', () {
        final decision = AccessControl.evaluateRedirect(
          isAuthenticated: true,
          role: 'USER',
          matchedLocation: route,
          fullUri: route,
        );
        expect(decision.location, '/vehicles');
        expect(decision.deniedMessage, isNotNull);
      });
    }

    test('default home for USER is /vehicles', () {
      expect(AccessControl.defaultHomeForRole('USER'), '/vehicles');
    });

    test('authenticated DRIVER on /vehicles redirects to /driver/profile', () {
      final decision = AccessControl.evaluateRedirect(
        isAuthenticated: true,
        role: 'DRIVER',
        matchedLocation: '/vehicles',
        fullUri: '/vehicles',
      );
      expect(decision.location, '/driver/profile');
    });
  });

  group('AccessControl nav items', () {
    test('ADMIN has 4 items with pending badge on Drivers', () {
      final items = AccessControl.navItemsForRole('ADMIN');
      expect(items.map((e) => e.route), [
        '/dashboard',
        '/vehicles',
        '/drivers',
        '/alerts',
      ]);
      expect(items.where((e) => e.showPendingBadge).single.route, '/drivers');
    });

    test('USER has only the Vehicles item', () {
      final items = AccessControl.navItemsForRole('USER');
      expect(items.map((e) => e.route), ['/vehicles']);
    });

    test('DRIVER has alerts, plus My vehicle only when assigned', () {
      final unassigned = AccessControl.navItemsForRole(
        'DRIVER',
        hasAssignedVehicle: false,
      );
      expect(unassigned.map((e) => e.route), ['/driver/profile', '/alerts']);

      final assigned = AccessControl.navItemsForRole(
        'DRIVER',
        hasAssignedVehicle: true,
      );
      expect(assigned.map((e) => e.route), [
        '/driver/profile',
        '/driver/vehicle',
        '/alerts',
      ]);
    });
  });
}
