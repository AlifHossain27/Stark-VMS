import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'app_toast.dart';

/// Opens a stored document URL in a new browser tab.
class DocumentLinkButton extends StatelessWidget {
  final String? url;
  final String label;
  final Key? buttonKey;

  const DocumentLinkButton({
    super.key,
    required this.url,
    this.label = 'Open',
    this.buttonKey,
  });

  static Future<void> open(BuildContext context, String? url) async {
    if (url == null || url.trim().isEmpty) {
      AppToast.error(
        context,
        'This document has not been uploaded yet.',
        title: 'Document unavailable',
      );
      return;
    }

    final uri = Uri.tryParse(url.trim());
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      AppToast.error(
        context,
        'The stored document URL is invalid.',
        title: 'Document unavailable',
      );
      return;
    }

    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      AppToast.error(
        context,
        'Could not open the document in a new tab.',
        title: 'Document unavailable',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      key: buttonKey,
      onPressed: () => open(context, url),
      icon: const Icon(Icons.open_in_new_rounded, size: AppSpacing.s16),
      label: Text(label),
      style: TextButton.styleFrom(foregroundColor: AppColors.primary),
    );
  }
}
