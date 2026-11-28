import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/vehicle_detail_provider.dart';
import '../widgets/vehicle_detail_view.dart';

class VehicleDetailScreen extends StatelessWidget {
  final int vehicleId;

  const VehicleDetailScreen({
    super.key,
    required this.vehicleId,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => VehicleDetailProvider(),
      child: VehicleDetailView(vehicleId: vehicleId),
    );
  }
}
