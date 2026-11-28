import 'package:flutter/material.dart';

import '../models/vehicle.dart';
import '../screens/vehicle_form_screen.dart';
import '../services/driver_api_service.dart';
import '../services/vehicle_api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Presents the full vehicle form as a focused modal pop-up for create and edit.
class VehicleFormDialog extends StatelessWidget {
  static const double maxWidth = 720;
  static const double maxHeight = 760;

  final Vehicle? vehicle;
  final VehicleApiService? vehicleApiService;
  final DriverApiService? driverApiService;

  const VehicleFormDialog({
    super.key,
    this.vehicle,
    this.vehicleApiService,
    this.driverApiService,
  });

  static Future<bool?> show(BuildContext context, [Vehicle? vehicle]) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => VehicleFormDialog(vehicle: vehicle),
    );
  }

  @override
  Widget build(BuildContext context) {
    final form = VehicleFormScreen(
      vehicle: vehicle,
      showAppBar: false,
      isModal: true,
      vehicleApiService: vehicleApiService,
      driverApiService: driverApiService,
    );

    final screen = MediaQuery.of(context).size;
    if (screen.width < 700) {
      return SafeArea(
        child: Dialog.fullscreen(
          key: const Key('vehicle-form-dialog'),
          backgroundColor: AppColors.background,
          child: form,
        ),
      );
    }

    final dialogWidth = (screen.width - (2 * AppSpacing.s24))
        .clamp(0.0, maxWidth)
        .toDouble();
    final dialogHeight = (screen.height - (2 * AppSpacing.s32))
        .clamp(360.0, maxHeight)
        .toDouble();

    return Dialog(
      key: const Key('vehicle-form-dialog'),
      backgroundColor: AppColors.surface,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s24,
        vertical: AppSpacing.s32,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Container(
        width: dialogWidth,
        height: dialogHeight,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadows.cardHover,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: form,
        ),
      ),
    );
  }
}
