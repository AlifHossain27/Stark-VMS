import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';

/// KPI card with a tinted icon chip, animated count-up number, and hover lift.
class KpiTile extends StatelessWidget {
  final String? label;
  final String? title;
  final dynamic value;
  final String Function(num value)? formatter;
  final IconData icon;
  final Color? color;
  final Color? iconColor;
  final Color? iconBackground;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool animate;
  final int index;

  const KpiTile({
    super.key,
    this.label,
    this.title,
    required this.value,
    required this.icon,
    this.formatter,
    this.color,
    this.iconColor,
    this.iconBackground,
    this.subtitle,
    this.onTap,
    this.animate = true,
    this.index = 0,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveLabel = title ?? label ?? '';
    final fg = color ?? iconColor ?? AppColors.primary;
    final bg = iconBackground ?? (color != null ? color!.withAlpha(24) : AppColors.primaryTint);
    final fmt = formatter ?? (v) => v.toInt().toString();

    final isPureNum = value is num;
    final parsedNum = isPureNum ? value as num : (value is String ? num.tryParse(value) : null);

    return AppEntrance(
      index: index,
      animate: animate,
      child: AppHoverLift(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(AppRadius.input),
                  ),
                  child: Icon(icon, size: 18, color: fg),
                ),
                const Spacer(),
                if (onTap != null)
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            if (parsedNum != null)
              AppCountUp(
                value: parsedNum,
                formatter: fmt,
                style: AppTextStyles.h2.copyWith(
                  color: AppColors.deepBlue,
                  fontWeight: FontWeight.w800,
                ),
              )
            else
              Text(
                value?.toString() ?? '',
                style: AppTextStyles.h2.copyWith(
                  color: AppColors.deepBlue,
                  fontWeight: FontWeight.w800,
                ),
              ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              effectiveLabel,
              style: AppTextStyles.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (subtitle != null) ...[
              const SizedBox(height: AppSpacing.s4),
              Text(
                subtitle!,
                style: AppTextStyles.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
