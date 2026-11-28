import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/vehicle_detail_provider.dart';
import '../widgets/vehicle_detail_view.dart';

class VehicleDetailScreen extends StatelessWidget {
  final int vehicleId;
  final http.Client? httpClient;

  const VehicleDetailScreen({
    super.key,
    required this.vehicleId,
    this.httpClient,
  });

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthProvider>();

    return ChangeNotifierProvider(
      create: (_) => VehicleDetailProvider(
        authProvider: auth,
        httpClient: httpClient,
      ),
      child: VehicleDetailView(vehicleId: vehicleId),
    );
  }
}
