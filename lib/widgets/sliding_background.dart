import 'dart:math' as math;
import 'package:flutter/material.dart';

class SlidingBackground extends StatefulWidget {
  final Widget child;
  final PageController? pageController;

  const SlidingBackground({
    super.key,
    required this.child,
    this.pageController,
  });

  @override
  State<SlidingBackground> createState() => _SlidingBackgroundState();
}

class _SlidingBackgroundState extends State<SlidingBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;
  double _pageOffset = 0.0;

  static const String _bgImageUrl =
      'https://res.cloudinary.com/dmqceqtbw/image/upload/v1794493400/back_phsuqp.png';

  @override
  void initState() {
    super.initState();
    // Continuous soft ambient pan loop (20 seconds per cycle, reversing smoothly)
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat(reverse: true);

    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutSine,
    );

    widget.pageController?.addListener(_onPageScroll);
  }

  void _onPageScroll() {
    if (widget.pageController != null && widget.pageController!.hasClients) {
      final page = widget.pageController!.page ?? 0.0;
      if (mounted && (page - _pageOffset).abs() > 0.005) {
        setState(() {
          _pageOffset = page;
        });
      }
    }
  }

  @override
  void didUpdateWidget(SlidingBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageController != widget.pageController) {
      oldWidget.pageController?.removeListener(_onPageScroll);
      widget.pageController?.addListener(_onPageScroll);
    }
  }

  @override
  void dispose() {
    widget.pageController?.removeListener(_onPageScroll);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      child: widget.child,
      builder: (context, child) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;

        // Image extra width for smooth panning without cropping edges
        final extraWidth = screenWidth * 0.45;
        final totalWidth = screenWidth + extraWidth;

        // 1. Continuous idle ambient pan left & right (smooth sine movement)
        final ambientPan =
            (math.sin(_animation.value * math.pi * 2) * 0.5 + 0.5) *
                (extraWidth * 0.35);

        // 2. Synchronized page swipe movement (swipe between tabs shifts background)
        final swipeShift = (_pageOffset * (extraWidth * 0.20));

        double totalXShift = -(ambientPan + swipeShift);
        if (totalXShift < -extraWidth) totalXShift = -extraWidth;
        if (totalXShift > 0) totalXShift = 0;

        return Stack(
          children: [
            // Deep ink canvas behind everything.
            const ColoredBox(color: Color(0xFF05080F)),

            // Panning atmospheric artwork.
            Positioned(
              left: totalXShift,
              top: 0,
              bottom: 0,
              width: totalWidth,
              child: Opacity(
                opacity: 0.55,
                child: Image.network(
                  _bgImageUrl,
                  fit: BoxFit.cover,
                  height: screenHeight,
                  alignment: Alignment.centerLeft,
                  errorBuilder: (context, error, stackTrace) => Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF05080F),
                          Color(0xFF0B162C),
                          Color(0xFF080D1C),
                        ],
                      ),
                    ),
                  ),
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),

            // Vertical tonal veil keeps foreground content readable.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF05080F).withValues(alpha: 0.74),
                      const Color(0xFF070E1E).withValues(alpha: 0.58),
                      const Color(0xFF05080F).withValues(alpha: 0.82),
                    ],
                    stops: const [0.0, 0.5, 1.0],
                  ),
                ),
              ),
            ),

            // Soft aurora glow that drifts with the ambient animation.
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(
                        0.2 * math.sin(_animation.value * math.pi),
                        -0.55,
                      ),
                      radius: 1.25,
                      colors: [
                        const Color(0xFF2DD4E8).withValues(alpha: 0.10),
                        const Color(0xFF6D5DF6).withValues(alpha: 0.05),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              ),
            ),

            // Main screen content.
            if (child != null) child,
          ],
        );
      },
    );
  }
}
