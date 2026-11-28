import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';

/// Three-step animated verification status stepper: Profile -> Under review -> Verified.
class StatusStepper extends StatelessWidget {
  final String verificationStatus;

  const StatusStepper({super.key, required this.verificationStatus});

  int get _activeStep {
    switch (verificationStatus.toUpperCase()) {
      case 'PENDING':
        return 1;
      case 'VERIFIED':
        return 2;
      case 'REJECTED':
      case 'INCOMPLETE':
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = _activeStep;
    final isRejected = verificationStatus.toUpperCase() == 'REJECTED';
    final duration = Motion.effectiveDuration(context, Motion.base);

    const steps = ['Profile', 'Under review', 'Verified'];

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 600;
        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int i = 0; i < steps.length; i++) ...[
                _StepPill(
                  index: i + 1,
                  label: steps[i],
                  isCompleted: i < step || (i == 2 && step == 2),
                  isCurrent: i == step,
                  isError: i == 0 && isRejected,
                  duration: duration,
                ),
                if (i < steps.length - 1)
                  Padding(
                    padding: const EdgeInsets.only(
                      left: AppSpacing.s12,
                      top: AppSpacing.s4,
                      bottom: AppSpacing.s4,
                    ),
                    child: AnimatedContainer(
                      duration: duration,
                      curve: Motion.stateCurve,
                      width: 2,
                      height: AppSpacing.s16,
                      color: i < step ? AppColors.primary : AppColors.border,
                    ),
                  ),
              ],
            ],
          );
        }

        return Row(
          children: [
            for (int i = 0; i < steps.length; i++) ...[
              _StepPill(
                index: i + 1,
                label: steps[i],
                isCompleted: i < step || (i == 2 && step == 2),
                isCurrent: i == step,
                isError: i == 0 && isRejected,
                duration: duration,
              ),
              if (i < steps.length - 1)
                Expanded(
                  child: AnimatedContainer(
                    duration: duration,
                    curve: Motion.stateCurve,
                    height: 2,
                    margin:
                        const EdgeInsets.symmetric(horizontal: AppSpacing.s8),
                    color: i < step ? AppColors.primary : AppColors.border,
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _StepPill extends StatelessWidget {
  final int index;
  final String label;
  final bool isCompleted;
  final bool isCurrent;
  final bool isError;
  final Duration duration;

  const _StepPill({
    required this.index,
    required this.label,
    required this.isCompleted,
    required this.isCurrent,
    required this.isError,
    required this.duration,
  });

  @override
  Widget build(BuildContext context) {
    final Color circleColor;
    final Color textColor;
    if (isError) {
      circleColor = AppColors.danger;
      textColor = AppColors.danger;
    } else if (isCompleted) {
      circleColor = AppColors.success;
      textColor = AppColors.deepBlue;
    } else if (isCurrent) {
      circleColor = AppColors.primary;
      textColor = AppColors.deepBlue;
    } else {
      circleColor = AppColors.border;
      textColor = AppColors.textSecondary;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: duration,
          curve: Motion.stateCurve,
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: circleColor,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: isCompleted && !isCurrent
                ? const Icon(Icons.check_rounded, size: 15, color: AppColors.white)
                : Text(
                    '$index',
                    style: AppTextStyles.label.copyWith(
                      color: (isCompleted || isCurrent || isError)
                          ? AppColors.white
                          : AppColors.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
        const SizedBox(width: AppSpacing.s8),
        Text(
          label,
          style: AppTextStyles.bodySmall.copyWith(
            color: textColor,
            fontWeight: isCurrent || isCompleted ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
