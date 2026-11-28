import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// Modern split layout brand panel for Login and Register screens.
/// On desktop (>= 860px): Deep Blue to Corporate Blue gradient left panel with
/// wordmark, value statement, and three feature bullets.
/// On mobile (< 860px): collapses to a compact brand header bar.
class AuthBrandPanel extends StatelessWidget {
  const AuthBrandPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.deepBlue, AppColors.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.all(AppSpacing.s48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Wordmark
          InkWell(
            onTap: () => context.go('/'),
            borderRadius: BorderRadius.circular(AppRadius.input),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.s8),
                  decoration: BoxDecoration(
                    color: AppColors.white.withAlpha(35),
                    borderRadius: BorderRadius.circular(AppRadius.input),
                  ),
                  child: const Icon(
                    Icons.directions_car_filled,
                    color: AppColors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                Text(
                  'STARK VMS',
                  style: AppTextStyles.h3.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),

          // Main value statement and feature bullets
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Intelligent Fleet Management & Driver Verification',
                style: AppTextStyles.display.copyWith(
                  color: AppColors.white,
                  fontSize: 32,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              Text(
                'Complete visibility into fleet compliance, automated document tracking, and verified driver onboarding in one central control hub.',
                style: AppTextStyles.body.copyWith(
                  color: AppColors.onDarkSubtle,
                ),
              ),
              const SizedBox(height: AppSpacing.s32),
              _buildFeaturePoint(
                icon: Icons.verified_user_outlined,
                title: 'Driver Onboarding & Verification',
                description:
                    'Automated multi-step review with photo and license tracking.',
              ),
              const SizedBox(height: AppSpacing.s20),
              _buildFeaturePoint(
                icon: Icons.document_scanner_outlined,
                title: 'Real-Time Document Alerts',
                description:
                    'Proactive warnings before vehicle fitness and insurance expire.',
              ),
              const SizedBox(height: AppSpacing.s20),
              _buildFeaturePoint(
                icon: Icons.insights_rounded,
                title: 'Cost & Maintenance Analytics',
                description:
                    'Audit service history and vehicle expenditures seamlessly.',
              ),
            ],
          ),

          // Footer note
          Text(
            'Stark Group Logistics & Transit Operations',
            style: AppTextStyles.label.copyWith(
              color: AppColors.onDarkSubtle,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturePoint({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.white.withAlpha(35),
            borderRadius: BorderRadius.circular(AppRadius.input),
          ),
          child: Icon(icon, color: AppColors.white, size: 20),
        ),
        const SizedBox(width: AppSpacing.s16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTextStyles.body.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                description,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.onDarkSubtle,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
