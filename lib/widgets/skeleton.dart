import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Soft pulsing placeholder used for loading states.
/// Respects reduced-motion settings by holding a steady opacity.
class SquadSkeleton extends StatefulWidget {
  final double? width;
  final double? height;
  final BoxShape shape;
  final double borderRadius;
  final Color? color;

  const SquadSkeleton({
    super.key,
    this.width,
    this.height,
    this.shape = BoxShape.rectangle,
    this.borderRadius = AppRadii.chip,
    this.color,
  });

  @override
  State<SquadSkeleton> createState() => _SquadSkeletonState();
}

class _SquadSkeletonState extends State<SquadSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduceMotion(context)) {
      _controller.stop();
      _controller.value = 0.5;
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
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final double opacity =
            0.30 + 0.35 * Curves.easeInOut.transform(_controller.value);
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: (widget.color ?? AppColors.surfaceRaised).withValues(
              alpha: opacity,
            ),
            shape: widget.shape,
            borderRadius: widget.shape == BoxShape.circle
                ? null
                : BorderRadius.circular(widget.borderRadius),
          ),
        );
      },
    );
  }
}
