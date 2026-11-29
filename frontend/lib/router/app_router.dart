import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../providers/auth_provider.dart';
import '../screens/alerts_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/driver_detail_screen.dart';
import '../screens/driver_form_screen.dart';
import '../screens/driver_profile_screen.dart';
import '../screens/driver_vehicle_screen.dart';
import '../screens/drivers_list_screen.dart';
import '../screens/landing_screen.dart';
import '../screens/login_screen.dart';
import '../screens/not_found_screen.dart';
import '../screens/register_screen.dart';
import '../screens/vehicle_detail_screen.dart';
import '../screens/vehicle_form_screen.dart';
import '../screens/vehicle_list_screen.dart';
import '../theme/motion.dart';
import '../widgets/app_shell.dart';
import 'access.dart';

class AppRouter {
  AppRouter._();

  /// Shared route transition: fade + 12px upward slide over base duration.
  /// Skipped when reduced motion is enabled.
  static CustomTransitionPage<void> _buildTransitionPage({
    required BuildContext context,
    required GoRouterState state,
    required Widget child,
  }) {
    final reduce = Motion.isReduced(context);
    return CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: reduce ? Duration.zero : Motion.base,
      reverseTransitionDuration: reduce ? Duration.zero : Motion.fast,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (reduce) return child;
        final curved = CurvedAnimation(
          parent: animation,
          curve: Motion.entranceCurve,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  static Widget Function(BuildContext, GoRouterState)? landingBuilder;
  static Widget Function(BuildContext, GoRouterState)? dashboardBuilder;
  static Widget Function(BuildContext, GoRouterState)? vehicleFormBuilder;
  static Widget Function(BuildContext, GoRouterState)? vehicleEditBuilder;

  static GoRouter createRouter(AuthProvider authProvider) {
    return GoRouter(
      initialLocation: '/',
      refreshListenable: authProvider,
      redirect: (context, state) {
        final decision = AccessControl.evaluateRedirect(
          isAuthenticated: authProvider.isAuthenticated,
          role: authProvider.user?.role,
          matchedLocation: state.matchedLocation,
          fullUri: state.uri.toString(),
        );

        if (decision.deniedMessage != null) {
          Future.microtask(() {
            authProvider.showBannerMessage(
              decision.deniedMessage!,
              isError: true,
            );
          });
        }

        return decision.location;
      },
      errorPageBuilder: (context, state) => _buildTransitionPage(
        context: context,
        state: state,
        child: const NotFoundScreen(),
      ),
      routes: [
        GoRoute(
          path: '/',
          pageBuilder: (context, state) => _buildTransitionPage(
            context: context,
            state: state,
            child:
                landingBuilder?.call(context, state) ?? const LandingScreen(),
          ),
        ),
        GoRoute(
          path: '/login',
          pageBuilder: (context, state) {
            final from = state.uri.queryParameters['from'];
            return _buildTransitionPage(
              context: context,
              state: state,
              child: LoginScreen(fromLocation: from),
            );
          },
        ),
        GoRoute(
          path: '/register',
          pageBuilder: (context, state) => _buildTransitionPage(
            context: context,
            state: state,
            child: const RegisterScreen(),
          ),
        ),
        ShellRoute(
          builder: (context, state, child) {
            return AppShell(
              currentLocation: state.matchedLocation,
              child: child,
            );
          },
          routes: [
            GoRoute(
              path: '/dashboard',
              pageBuilder: (context, state) => _buildTransitionPage(
                context: context,
                state: state,
                child:
                    dashboardBuilder?.call(context, state) ??
                    const DashboardScreen(),
              ),
            ),
            GoRoute(
              path: '/vehicles',
              pageBuilder: (context, state) => _buildTransitionPage(
                context: context,
                state: state,
                child: const VehicleListScreen(showNavBar: false),
              ),
              routes: [
                GoRoute(
                  path: 'new',
                  pageBuilder: (context, state) => _buildTransitionPage(
                    context: context,
                    state: state,
                    child:
                        vehicleFormBuilder?.call(context, state) ??
                        const VehicleFormScreen(),
                  ),
                ),
                GoRoute(
                  path: ':id/edit',
                  pageBuilder: (context, state) {
                    final id =
                        int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
                    return _buildTransitionPage(
                      context: context,
                      state: state,
                      child:
                          vehicleEditBuilder?.call(context, state) ??
                          VehicleFormScreen(vehicleId: id),
                    );
                  },
                ),
                GoRoute(
                  path: ':id',
                  pageBuilder: (context, state) {
                    final id =
                        int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
                    return _buildTransitionPage(
                      context: context,
                      state: state,
                      child: VehicleDetailScreen(vehicleId: id),
                    );
                  },
                ),
              ],
            ),
            GoRoute(
              path: '/alerts',
              pageBuilder: (context, state) => _buildTransitionPage(
                context: context,
                state: state,
                child: const AlertsScreen(),
              ),
            ),
            GoRoute(
              path: '/drivers',
              pageBuilder: (context, state) => _buildTransitionPage(
                context: context,
                state: state,
                child: const DriversListScreen(),
              ),
              routes: [
                GoRoute(
                  path: 'new',
                  pageBuilder: (context, state) => _buildTransitionPage(
                    context: context,
                    state: state,
                    child: const DriverFormScreen(),
                  ),
                ),
                GoRoute(
                  path: ':id',
                  pageBuilder: (context, state) {
                    final id =
                        int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
                    return _buildTransitionPage(
                      context: context,
                      state: state,
                      child: DriverDetailScreen(driverId: id),
                    );
                  },
                  routes: [
                    GoRoute(
                      path: 'edit',
                      pageBuilder: (context, state) {
                        final id = int.tryParse(
                          state.pathParameters['id'] ?? '',
                        );
                        return _buildTransitionPage(
                          context: context,
                          state: state,
                          child: DriverFormScreen(driverId: id),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
            GoRoute(
              path: '/driver/profile',
              pageBuilder: (context, state) => _buildTransitionPage(
                context: context,
                state: state,
                child: const DriverProfileScreen(),
              ),
            ),
            GoRoute(
              path: '/driver/vehicle',
              pageBuilder: (context, state) => _buildTransitionPage(
                context: context,
                state: state,
                child: const DriverVehicleScreen(),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static final GoRouter router = createRouter(AuthProvider());
}
