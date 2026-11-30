import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../app_toast.dart';
import 'footer_link_data.dart';

class FooterLink extends StatefulWidget {
  final FooterLinkItem item;

  const FooterLink({
    super.key,
    required this.item,
  });

  @override
  State<FooterLink> createState() => _FooterLinkState();
}

class _FooterLinkState extends State<FooterLink> {
  bool _isHovered = false;
  bool _isFocused = false;

  Future<void> _handleTap() async {
    if (widget.item.route != null) {
      context.go(widget.item.route!);
      return;
    }

    final url = widget.item.externalUrl;
    if (url == null) return;

    final uri = Uri.tryParse(url.trim());
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      AppToast.error(
        context,
        'This link is invalid.',
        title: 'Link unavailable',
      );
      return;
    }

    // externalApplication opens the URL in a new browser tab on the web.
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      AppToast.error(
        context,
        'Could not open the link in a new tab.',
        title: 'Link unavailable',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Informational labels (shipped features with no public route) are plain
    // text, not tappable links.
    final hasAction =
        widget.item.route != null || widget.item.externalUrl != null;

    if (!hasAction) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s4),
        child: Text(
          widget.item.label,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.onDarkSubtle,
          ),
        ),
      );
    }

    final textColor = _isHovered || _isFocused
        ? AppColors.white
        : AppColors.onDarkSubtle;

    return FocusableActionDetector(
      onShowFocusHighlight: (val) => setState(() => _isFocused = val),
      onShowHoverHighlight: (val) => setState(() => _isHovered = val),
      mouseCursor: SystemMouseCursors.click,
      actions: {
        ActivateIntent: CallbackAction<Intent>(onInvoke: (_) => _handleTap()),
      },
      child: GestureDetector(
        onTap: _handleTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s4),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            transform: Matrix4.translationValues(_isHovered ? 4 : 0, 0, 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.item.icon != null) ...[
                  Icon(
                    widget.item.icon,
                    size: 14,
                    color: textColor,
                  ),
                  const SizedBox(width: AppSpacing.s8),
                ],
                Flexible(
                  child: Text(
                    widget.item.label,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: textColor,
                      decoration: _isHovered ? TextDecoration.underline : TextDecoration.none,
                      decorationColor: AppColors.white,
                      decorationThickness: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
