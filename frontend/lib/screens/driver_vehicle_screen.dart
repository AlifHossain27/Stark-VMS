import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../models/driver.dart';
import '../providers/auth_provider.dart';
import '../providers/vehicle_detail_provider.dart';
import '../services/driver_api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../widgets/empty_state.dart';
import '../widgets/skeletons.dart';
import '../widgets/vehicle_detail_view.dart';

class DriverVehicleScreen extends StatefulWidget {
  final DriverApiService? driverApiService;
  final http.Client? httpClient;

  const DriverVehicleScreen({
    super.key,
    this.driverApiService,
    this.httpClient,
  });

  @override
  State<DriverVehicleScreen> createState() => _DriverVehicleScreenState();
}

class _DriverVehicleScreenState extends State<DriverVehicleScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  Driver? _driver;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAssignedVehicle());
  }

  Future<void> _loadAssignedVehicle() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final auth = context.read<AuthProvider>();
      final api = widget.driverApiService ??
          DriverApiService(
            client: widget.httpClient,
            tokenGetter: () => auth.token,
            onUnauthorized: () => auth.handleSessionExpired(),
            onSlowStateChanged: (slow) => auth.setServerWakingUp(slow),
          );
      final me = await api.getMe();
      if (mounted) {
        setState(() {
          _driver = me;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Failed to load assigned vehicle: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: SkeletonCard(height: 360)),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: EmptyState(
            icon: Icons.error_outline,
            title: 'Failed to load vehicle',
            message: _errorMessage!,
            actionLabel: 'Retry',
            onAction: _loadAssignedVehicle,
          ),
        ),
      );
    }

    final assigned = _driver?.assignedVehicle;
    if (assigned == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: EmptyState(
              icon: Icons.directions_car_outlined,
              title: 'No Vehicle Assigned',
              message:
                  'You currently have no fleet vehicle assigned to your profile. Once an administrator assigns a vehicle to you, its details, documentation, and maintenance history will appear here.',
            ),
          ),
        ),
      );
    }

    return ChangeNotifierProvider(
      create: (_) => VehicleDetailProvider(
        authProvider: context.read<AuthProvider>(),
        httpClient: widget.httpClient,
      ),
      child: VehicleDetailView(
        vehicleId: assigned.id,
        readOnly: true,
        allowMaintenanceWrite: true,
      ),
    );
  }
}
