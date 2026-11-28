import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/motion.dart';

/// Slow, low-contrast shimmer placeholder block.
class SkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final double borderRadius;

  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = AppRadius.input,
  });

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Motion.shimmer,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.isReduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = Motion.isReduced(context);
    if (reduce) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: AppColors.border,
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final color = Color.lerp(
          AppColors.border,
          AppColors.background,
          _controller.value * 0.65,
        );
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
        );
      },
    );
  }
}

class SkeletonCard extends StatelessWidget {
  final double height;

  const SkeletonCard({super.key, this.height = 140});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(AppSpacing.s24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              SkeletonBox(width: 36, height: 36),
              SizedBox(width: AppSpacing.s12),
              SkeletonBox(width: 120, height: 16),
            ],
          ),
          SkeletonBox(width: 180, height: 28),
          SkeletonBox(width: 140, height: 14),
        ],
      ),
    );
  }
}

class SkeletonKpiGrid extends StatelessWidget {
  final int count;

  const SkeletonKpiGrid({super.key, this.count = 4});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final columns = width > 1024 ? 4 : (width > 640 ? 2 : 1);

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: AppSpacing.s16,
        mainAxisSpacing: AppSpacing.s16,
        mainAxisExtent: 148,
      ),
      itemCount: count,
      itemBuilder: (context, index) => const SkeletonCard(height: 148),
    );
  }
}

class SkeletonTableRows extends StatelessWidget {
  final int rows;

  const SkeletonTableRows({super.key, this.rows = 6});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        children: List.generate(rows, (index) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: index == rows - 1 ? 0 : AppSpacing.s16,
            ),
            child: const Row(
              children: [
                SkeletonBox(width: 36, height: 36, borderRadius: 18),
                SizedBox(width: AppSpacing.s12),
                Expanded(flex: 2, child: SkeletonBox(height: 16)),
                SizedBox(width: AppSpacing.s16),
                Expanded(flex: 2, child: SkeletonBox(height: 16)),
                SizedBox(width: AppSpacing.s16),
                Expanded(flex: 1, child: SkeletonBox(height: 24)),
              ],
            ),
          );
        }),
      ),
    );
  }
}
