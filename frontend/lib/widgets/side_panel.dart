import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';

/// Responsive overlay panel: slides in from the right on desktop (>= 700px)
/// and slides up as a bottom sheet on mobile (< 700px).
class SidePanel {
  SidePanel._();

  static Future<T?> show<T>({
    required BuildContext context,
    required String title,
    String? subtitle,
    required WidgetBuilder builder,
    double desktopWidth = 480,
  }) {
    final screenWidth = MediaQuery.of(context).size.width;
    final reduce = Motion.isReduced(context);
    final duration = reduce ? Duration.zero : Motion.base;

    if (screenWidth < 700) {
      return showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.card),
          ),
        ),
        builder: (sheetContext) {
          final bottomInset = MediaQuery.of(sheetContext).viewInsets.bottom;
          return Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(sheetContext).size.height * 0.9,
              ),
              child: _PanelScaffold(
                title: title,
                subtitle: subtitle,
                child: builder(sheetContext),
              ),
            ),
          );
        },
      );
    }

    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close $title',
      barrierColor: AppColors.deepBlue.withAlpha(110),
      transitionDuration: duration,
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: AppColors.surface,
            elevation: 8,
            child: SizedBox(
              width: desktopWidth,
              height: double.infinity,
              child: _PanelScaffold(
                title: title,
                subtitle: subtitle,
                child: builder(dialogContext),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        if (reduce) return child;
        final slide = Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(CurvedAnimation(
          parent: animation,
          curve: Motion.entranceCurve,
        ));
        return SlideTransition(position: slide, child: child);
      },
    );
  }
}

class _PanelScaffold extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;

  const _PanelScaffold({
    required this.title,
    this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s24,
            AppSpacing.s16,
            AppSpacing.s16,
            AppSpacing.s16,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.h3),
                    if (subtitle != null) ...[
                      const SizedBox(height: AppSpacing.s4),
                      Text(subtitle!, style: AppTextStyles.bodySmall),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1, color: AppColors.border),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.s24),
            child: child,
          ),
        ),
      ],
    );
  }
}
