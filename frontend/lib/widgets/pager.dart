import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// Server-side pagination bar with total count, page size selector (10, 25, 50),
/// and previous/next controls.
class Pager extends StatelessWidget {
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;
  final bool first;
  final bool last;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onSizeChanged;
  final List<int> pageSizes;

  const Pager({
    super.key,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
    required this.first,
    required this.last,
    required this.onPageChanged,
    required this.onSizeChanged,
    this.pageSizes = const [10, 25, 50],
  });

  @override
  Widget build(BuildContext context) {
    final start = totalElements == 0 ? 0 : (page * size) + 1;
    final end = totalElements == 0
        ? 0
        : ((page + 1) * size).clamp(0, totalElements);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Wrap(
        spacing: AppSpacing.s16,
        runSpacing: AppSpacing.s8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Showing $start-$end of $totalElements',
            style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w600),
          ),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Rows:', style: AppTextStyles.bodySmall),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s8),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.input),
                  border: Border.all(color: AppColors.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: pageSizes.contains(size) ? size : pageSizes.first,
                    isDense: true,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    items: pageSizes
                        .map(
                          (s) => DropdownMenuItem<int>(
                            value: s,
                            child: Text('$s'),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null && val != size) {
                        onSizeChanged(val);
                      }
                    },
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Previous page',
                onPressed: first || page <= 0 ? null : () => onPageChanged(page - 1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Text(
                'Page ${totalPages == 0 ? 0 : page + 1} of $totalPages',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              IconButton(
                tooltip: 'Next page',
                onPressed: last || totalPages == 0 || page + 1 >= totalPages
                    ? null
                    : () => onPageChanged(page + 1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
