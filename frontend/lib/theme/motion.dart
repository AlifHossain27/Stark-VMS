import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'app_colors.dart';
import 'app_spacing.dart';

/// Shared motion tokens and helpers.
///
/// Durations and curves are centralized here; widgets must never hard-code
/// animation durations or curves. Respects [MediaQuery.disableAnimationsOf].
class Motion {
  Motion._();

  static const Duration fast = Duration(milliseconds: 150);
  static const Duration base = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 400);
  static const Duration shimmer = Duration(milliseconds: 1400);
  static const Duration staggerDelay = Duration(milliseconds: 35);

  static const Curve entranceCurve = Curves.easeOutCubic;
  static const Curve stateCurve = Curves.easeInOut;

  static const int maxStaggerItems = 8;

  static bool isReduced(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  static Duration effectiveDuration(BuildContext context, Duration duration) {
    return isReduced(context) ? Duration.zero : duration;
  }
}

/// Fades and slides up a widget once on first build, respecting reduced motion.
///
/// Pass [animate] = false (e.g. after the first data load or on paging/sorting)
/// to render immediately without replaying the entrance.
class AppEntrance extends StatelessWidget {
  final Widget child;
  final int index;
  final bool animate;
  final double offsetY;

  const AppEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.animate = true,
    this.offsetY = 12,
  });

  @override
  Widget build(BuildContext context) {
    if (!animate || Motion.isReduced(context)) {
      return child;
    }

    final clampedIndex = index.clamp(0, Motion.maxStaggerItems - 1);
    final delay = Motion.staggerDelay * clampedIndex;

    return child
        .animate(delay: delay)
        .fadeIn(duration: Motion.base, curve: Motion.entranceCurve)
        .slideY(
          begin: offsetY / 100,
          end: 0,
          duration: Motion.base,
          curve: Motion.entranceCurve,
        );
  }
}

/// Desktop hover lift (+2px upward translate and elevated shadow).
class AppHoverLift extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;
  final Color? color;
  final Border? border;
  final EdgeInsetsGeometry? padding;

  const AppHoverLift({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius,
    this.color,
    this.border,
    this.padding,
  });

  @override
  State<AppHoverLift> createState() => _AppHoverLiftState();
}

class _AppHoverLiftState extends State<AppHoverLift> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduce = Motion.isReduced(context);
    final radius = widget.borderRadius ?? BorderRadius.circular(AppRadius.card);

    final double translateY = reduce
        ? 0
        : (_pressed ? 0 : (_hovered ? -2 : 0));

    final container = AnimatedContainer(
      duration: Motion.effectiveDuration(context, Motion.fast),
      curve: Motion.stateCurve,
      transform: Matrix4.translationValues(0, translateY, 0),
      padding: widget.padding,
      decoration: BoxDecoration(
        color: widget.color ?? AppColors.surface,
        borderRadius: radius,
        border: widget.border ?? Border.all(color: AppColors.border),
        boxShadow: _hovered && !reduce ? AppShadows.cardHover : AppShadows.card,
      ),
      child: widget.child,
    );

    if (widget.onTap == null) {
      return MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: container,
      );
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: container,
      ),
    );
  }
}

/// Animates a numeric KPI value from 0 to [value] once when first shown.
class AppCountUp extends StatelessWidget {
  final num value;
  final String Function(num current) formatter;
  final TextStyle? style;
  final bool animate;

  const AppCountUp({
    super.key,
    required this.value,
    required this.formatter,
    this.style,
    this.animate = true,
  });

  @override
  Widget build(BuildContext context) {
    if (!animate || Motion.isReduced(context)) {
      return Text(formatter(value), style: style);
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: Motion.slow,
      curve: Motion.entranceCurve,
      builder: (context, current, _) {
        final displayValue = value is int ? current.round() : current;
        return Text(formatter(displayValue), style: style);
      },
    );
  }
}
