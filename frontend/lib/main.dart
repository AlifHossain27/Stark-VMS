import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'providers/alerts_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/dashboard_provider.dart';
import 'providers/driver_admin_provider.dart';
import 'providers/vehicle_provider.dart';
import 'router/app_router.dart';
import 'services/alert_api_service.dart';
import 'services/dashboard_api_service.dart';
import 'services/driver_api_service.dart';
import 'services/upload_service.dart';
import 'services/vehicle_api_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();

  final authProvider = AuthProvider();
  await authProvider.initialize();

  runApp(StarkVmsApp(authProvider: authProvider));
}

class StarkVmsApp extends StatefulWidget {
  final AuthProvider authProvider;

  const StarkVmsApp({
    super.key,
    required this.authProvider,
  });

  @override
  State<StarkVmsApp> createState() => _StarkVmsAppState();
}

class _StarkVmsAppState extends State<StarkVmsApp> {
  late final GoRouter _router;
  late final VehicleApiService _vehicleApiService;
  late final VehicleProvider _vehicleProvider;
  late final DriverApiService _driverApiService;
  late final DriverAdminProvider _driverAdminProvider;
  late final AlertsProvider _alertsProvider;
  late final DashboardProvider _dashboardProvider;
  late final UploadService _uploadService;

  @override
  void initState() {
    super.initState();
    _router = AppRouter.createRouter(widget.authProvider);

    String? tokenGetter() => widget.authProvider.token;
    void onUnauthorized() => widget.authProvider.handleSessionExpired();

    _vehicleApiService = VehicleApiService(
      tokenGetter: tokenGetter,
      onUnauthorized: onUnauthorized,
    );
    _vehicleProvider = VehicleProvider(apiService: _vehicleApiService);

    _driverApiService = DriverApiService(
      tokenGetter: tokenGetter,
      onUnauthorized: onUnauthorized,
    );
    _driverAdminProvider = DriverAdminProvider(
      apiService: _driverApiService,
      authProvider: widget.authProvider,
    );

    _alertsProvider = AlertsProvider(
      apiService: AlertApiService(
        tokenGetter: tokenGetter,
        onUnauthorized: onUnauthorized,
      ),
    );

    _dashboardProvider = DashboardProvider(
      apiService: DashboardApiService(
        tokenGetter: tokenGetter,
        onUnauthorized: onUnauthorized,
      ),
    );

    _uploadService = UploadService(
      tokenGetter: tokenGetter,
      onUnauthorized: onUnauthorized,
      onSlowStateChanged: (slow) => widget.authProvider.setServerWakingUp(slow),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.authProvider),
        ChangeNotifierProvider.value(value: _vehicleProvider),
        ChangeNotifierProvider.value(value: _driverAdminProvider),
        ChangeNotifierProvider.value(value: _alertsProvider),
        ChangeNotifierProvider.value(value: _dashboardProvider),
        Provider<UploadService>.value(value: _uploadService),
      ],
      child: MaterialApp.router(
        title: 'Stark Group VMS',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        routerConfig: _router,
      ),
    );
  }
}
