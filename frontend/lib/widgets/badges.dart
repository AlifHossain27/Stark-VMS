import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';

class _BadgeStyle {
  final Color foreground;
  final Color background;
  final Color border;
  final String label;
  final bool showDot;

  const _BadgeStyle({
    required this.foreground,
    required this.background,
    required this.border,
    required this.label,
    this.showDot = true,
  });
}

class _BaseBadge extends StatelessWidget {
  final _BadgeStyle style;
  final String semanticsLabel;

  const _BaseBadge({
    required this.style,
    required this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final duration = Motion.effectiveDuration(context, Motion.fast);

    return Semantics(
      label: semanticsLabel,
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: Motion.stateCurve,
        switchOutCurve: Motion.stateCurve,
        child: Container(
          key: ValueKey('${style.label}-${style.foreground.toARGB32()}'),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s8,
            vertical: AppSpacing.s4,
          ),
          decoration: BoxDecoration(
            color: style.background,
            borderRadius: BorderRadius.circular(AppRadius.input),
            border: Border.all(color: style.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (style.showDot) ...[
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: style.foreground,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppSpacing.s4),
              ],
              Flexible(
                child: Text(
                  style.label,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.label.copyWith(
                    color: style.foreground,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vehicle status badge: ACTIVE, INACTIVE, MAINTENANCE.
class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final upper = status.toUpperCase();
    final _BadgeStyle style;
    switch (upper) {
      case 'ACTIVE':
        style = const _BadgeStyle(
          foreground: AppColors.success,
          background: AppColors.successTint,
          border: AppColors.successTintBorder,
          label: 'ACTIVE',
        );
        break;
      case 'MAINTENANCE':
        style = const _BadgeStyle(
          foreground: AppColors.primary,
          background: AppColors.primaryTint,
          border: AppColors.primaryTintBorder,
          label: 'MAINTENANCE',
        );
        break;
      case 'INACTIVE':
      default:
        style = _BadgeStyle(
          foreground: AppColors.textPrimary,
          background: AppColors.neutralTint,
          border: AppColors.border,
          label: upper.isEmpty ? 'INACTIVE' : upper,
        );
        break;
    }
    return _BaseBadge(
      style: style,
      semanticsLabel: 'Vehicle status ${style.label}',
    );
  }
}

/// Expiry status badge: VALID, EXPIRING_SOON, EXPIRED, NO_EXPIRY.
class ExpiryBadge extends StatelessWidget {
  final String status;

  const ExpiryBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final upper = status.toUpperCase();
    final _BadgeStyle style;
    switch (upper) {
      case 'VALID':
        style = const _BadgeStyle(
          foreground: AppColors.success,
          background: AppColors.successTint,
          border: AppColors.successTintBorder,
          label: 'VALID',
        );
        break;
      case 'EXPIRING_SOON':
        style = const _BadgeStyle(
          foreground: AppColors.warning,
          background: AppColors.warningTint,
          border: AppColors.warningTintBorder,
          label: 'EXPIRING SOON',
        );
        break;
      case 'EXPIRED':
        style = const _BadgeStyle(
          foreground: AppColors.danger,
          background: AppColors.surface,
          border: AppColors.danger,
          label: 'EXPIRED',
        );
        break;
      case 'NO_EXPIRY':
      default:
        style = const _BadgeStyle(
          foreground: AppColors.textSecondary,
          background: AppColors.neutralTint,
          border: AppColors.border,
          label: 'NO EXPIRY',
          showDot: false,
        );
        break;
    }
    return _BaseBadge(
      style: style,
      semanticsLabel: 'Expiry status ${style.label}',
    );
  }
}

/// Driver verification badge: INCOMPLETE, PENDING, VERIFIED, REJECTED.
class VerificationBadge extends StatelessWidget {
  final String status;

  const VerificationBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final upper = status.toUpperCase();
    final _BadgeStyle style;
    switch (upper) {
      case 'VERIFIED':
        style = const _BadgeStyle(
          foreground: AppColors.success,
          background: AppColors.successTint,
          border: AppColors.successTintBorder,
          label: 'VERIFIED',
        );
        break;
      case 'PENDING':
        style = const _BadgeStyle(
          foreground: AppColors.primary,
          background: AppColors.primaryTint,
          border: AppColors.primaryTintBorder,
          label: 'PENDING',
        );
        break;
      case 'REJECTED':
        style = const _BadgeStyle(
          foreground: AppColors.danger,
          background: AppColors.surface,
          border: AppColors.danger,
          label: 'REJECTED',
        );
        break;
      case 'INCOMPLETE':
      default:
        style = const _BadgeStyle(
          foreground: AppColors.textSecondary,
          background: AppColors.neutralTint,
          border: AppColors.border,
          label: 'INCOMPLETE',
        );
        break;
    }
    return _BaseBadge(
      style: style,
      semanticsLabel: 'Verification status ${style.label}',
    );
  }
}

/// User role badge: ADMIN, USER, DRIVER.
class RoleBadge extends StatelessWidget {
  final String role;
  final bool onDark;

  const RoleBadge({
    super.key,
    required this.role,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final upper = role.toUpperCase();
    if (onDark) {
      return _BaseBadge(
        style: _BadgeStyle(
          foreground: AppColors.white,
          background: AppColors.onDarkRaised,
          border: AppColors.onDarkRaisedBorder,
          label: upper,
          showDot: false,
        ),
        semanticsLabel: 'Role $upper',
      );
    }

    final _BadgeStyle style;
    switch (upper) {
      case 'ADMIN':
        style = _BadgeStyle(
          foreground: AppColors.deepBlue,
          background: AppColors.deepBlue.withAlpha(20),
          border: AppColors.deepBlue.withAlpha(50),
          label: 'ADMIN',
          showDot: false,
        );
        break;
      case 'DRIVER':
        style = const _BadgeStyle(
          foreground: AppColors.primary,
          background: AppColors.primaryTint,
          border: AppColors.primaryTintBorder,
          label: 'DRIVER',
          showDot: false,
        );
        break;
      case 'USER':
      default:
        style = _BadgeStyle(
          foreground: AppColors.textPrimary,
          background: AppColors.neutralTint,
          border: AppColors.border,
          label: upper.isEmpty ? 'USER' : upper,
          showDot: false,
        );
        break;
    }
    return _BaseBadge(
      style: style,
      semanticsLabel: 'Role ${style.label}',
    );
  }
}
