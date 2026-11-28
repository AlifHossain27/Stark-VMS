import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';

class FilterChipOption<T> {
  final T value;
  final String label;

  const FilterChipOption({required this.value, required this.label});
}

/// Animated horizontal bar of selectable filter chips.
class FilterChipBar<T> extends StatelessWidget {
  final List<FilterChipOption<T>> options;
  final T selectedValue;
  final ValueChanged<T> onSelected;

  const FilterChipBar({
    super.key,
    required this.options,
    required this.selectedValue,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final duration = Motion.effectiveDuration(context, Motion.fast);

    return Wrap(
      spacing: AppSpacing.s8,
      runSpacing: AppSpacing.s8,
      children: options.map((option) {
        final isSelected = option.value == selectedValue;
        return InkWell(
          onTap: () => onSelected(option.value),
          borderRadius: BorderRadius.circular(AppRadius.input),
          child: AnimatedContainer(
            duration: duration,
            curve: Motion.stateCurve,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s12,
              vertical: AppSpacing.s8,
            ),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.primary : AppColors.neutralTint,
              borderRadius: BorderRadius.circular(AppRadius.input),
              border: Border.all(
                color: isSelected ? AppColors.primary : AppColors.border,
              ),
            ),
            child: Text(
              option.label,
              style: AppTextStyles.label.copyWith(
                color: isSelected ? AppColors.white : AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
