import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'providers/vehicle_provider.dart';
import 'router/app_router.dart';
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

  @override
  void initState() {
    super.initState();
    _router = AppRouter.createRouter(widget.authProvider);
    _vehicleApiService = VehicleApiService(
      tokenGetter: () => widget.authProvider.token,
      onUnauthorized: () => widget.authProvider.logout(),
    );
    _vehicleProvider = VehicleProvider(apiService: _vehicleApiService);
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.authProvider),
        ChangeNotifierProvider.value(value: _vehicleProvider),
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
