import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

enum AvatarSize {
  small(32),
  medium(40),
  large(96);

  final double dimension;
  const AvatarSize(this.dimension);
}

/// Circular avatar with a thin border, initials fallback, and cross-origin
/// Flutter Web support via [WebHtmlElementStrategy.prefer].
class AppAvatar extends StatelessWidget {
  final String? imageUrl;
  final String name;
  final dynamic size;
  final String? heroTag;
  final bool onDark;

  const AppAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = AvatarSize.medium,
    this.heroTag,
    this.onDark = false,
  });

  String get _initials {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts[0].substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final double dim = size is AvatarSize
        ? (size as AvatarSize).dimension
        : (size is num ? (size as num).toDouble() : AvatarSize.medium.dimension);
    final hasUrl = imageUrl != null && imageUrl!.trim().isNotEmpty;

    final avatarContent = Container(
      width: dim,
      height: dim,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: onDark ? AppColors.onDarkRaised : AppColors.primaryTint,
        border: Border.all(
          color: onDark ? AppColors.onDarkRaisedBorder : AppColors.border,
          width: size == AvatarSize.large ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasUrl
          ? Image.network(
              imageUrl!,
              width: dim,
              height: dim,
              fit: BoxFit.cover,
              webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
              errorBuilder: (context, error, stackTrace) => _buildInitials(dim),
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return _buildInitials(dim);
              },
            )
          : _buildInitials(dim),
    );

    final labeled = Semantics(
      label: '$name avatar',
      image: hasUrl,
      child: avatarContent,
    );

    if (heroTag != null && heroTag!.isNotEmpty) {
      return Hero(
        tag: heroTag!,
        child: labeled,
      );
    }

    return labeled;
  }

  Widget _buildInitials(double dim) {
    final fontSize = dim * 0.36;
    return Center(
      child: Text(
        _initials,
        style: AppTextStyles.label.copyWith(
          color: onDark ? AppColors.white : AppColors.primary,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
