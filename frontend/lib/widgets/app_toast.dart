import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

enum _AppToastTone { success, error, info }

extension _AppToastToneStyle on _AppToastTone {
  IconData get icon {
    switch (this) {
      case _AppToastTone.success:
        return Icons.check_circle_outline_rounded;
      case _AppToastTone.error:
        return Icons.error_outline_rounded;
      case _AppToastTone.info:
        return Icons.info_outline_rounded;
    }
  }

  Color get color {
    switch (this) {
      case _AppToastTone.success:
        return AppColors.success;
      case _AppToastTone.error:
        return AppColors.danger;
      case _AppToastTone.info:
        return AppColors.primary;
    }
  }

  Color get tint {
    switch (this) {
      case _AppToastTone.success:
        return AppColors.successTint;
      case _AppToastTone.error:
        return AppColors.dangerTint;
      case _AppToastTone.info:
        return AppColors.primaryTint;
    }
  }
}

/// A small, elevated notification card used for confirmations and errors.
///
/// Keeps feedback consistent with the dialogs and cards instead of the flat,
/// full-color bar of a default SnackBar.
class AppToast {
  AppToast._();

  static const Duration duration = Duration(seconds: 4);
  static const double desktopBreakpoint = 1024;
  static const double maxWidth = 460;

  static void success(
    BuildContext context,
    String message, {
    String title = 'Success',
  }) =>
      _show(context, title: title, message: message, tone: _AppToastTone.success);

  static void error(
    BuildContext context,
    String message, {
    String title = 'Something went wrong',
  }) =>
      _show(context, title: title, message: message, tone: _AppToastTone.error);

  static void info(
    BuildContext context,
    String message, {
    String title = 'Updated',
  }) =>
      _show(context, title: title, message: message, tone: _AppToastTone.info);

  static void _show(
    BuildContext context, {
    required String title,
    required String message,
    required _AppToastTone tone,
  }) {
    final messenger = ScaffoldMessenger.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = screenWidth > desktopBreakpoint;
    final desktopLeftMargin = screenWidth - maxWidth - AppSpacing.s24;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        key: const Key('app-toast'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.transparent,
        elevation: 0,
        padding: EdgeInsets.zero,
        margin: isDesktop
            ? EdgeInsets.fromLTRB(
                desktopLeftMargin,
                0,
                AppSpacing.s24,
                AppSpacing.s24,
              )
            : const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.lg,
              ),
        duration: duration,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        content: _AppToastCard(
          title: title,
          message: message,
          tone: tone,
        ),
      ),
    );
  }
}

class _AppToastCard extends StatelessWidget {
  final String title;
  final String message;
  final _AppToastTone tone;

  const _AppToastCard({
    required this.title,
    required this.message,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppToast.maxWidth),
      child: Container(
        key: const Key('app-toast-card'),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadows.cardHover,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: AppSpacing.xl + AppSpacing.s8,
              height: AppSpacing.xl + AppSpacing.s8,
              decoration: BoxDecoration(
                color: tone.tint,
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
              child: Icon(
                tone.icon,
                size: AppSpacing.lg,
                color: tone.color,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.labelLarge.copyWith(
                      color: AppColors.deepBlue,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(message, style: AppTextStyles.bodySmall),
                ],
              ),
            ),
            IconButton(
              key: const Key('app-toast-dismiss'),
              onPressed: () =>
                  ScaffoldMessenger.of(context).hideCurrentSnackBar(),
              tooltip: 'Dismiss',
              icon: const Icon(
                Icons.close_rounded,
                size: AppSpacing.lg,
                color: AppColors.textSecondary,
              ),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }
}
