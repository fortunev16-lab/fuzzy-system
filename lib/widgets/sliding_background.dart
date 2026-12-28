import 'package:flutter/material.dart';

class SlidingBackground extends StatelessWidget {
  final Widget child;
  final PageController? pageController;

  const SlidingBackground({
    super.key,
    required this.child,
    this.pageController,
  });

  static const String _bgImageUrl =
      'https://res.cloudinary.com/dmqceqtbw/image/upload/v1797685567/Polish_20261219_160532366_1_fz20dw.png';

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Deep ink canvas behind everything.
        const ColoredBox(color: Color(0xFF05080F)),

        // Static atmospheric artwork layer.
        Positioned.fill(
          child: Image.network(
            _bgImageUrl,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            gaplessPlayback: true,
            // Blends the artwork onto the ink canvas in one paint pass.
            color: const Color(0x8C05080F),
            colorBlendMode: BlendMode.srcOver,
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
            // Fade the artwork in once it has a frame, so screens that open
            // later (for example the Collab board) never pop it in.
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded) return child;
              return AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: const Duration(milliseconds: 460),
                curve: Curves.easeOut,
                child: child,
              );
            },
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

        // Soft aurora glow over the artwork.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.0, -0.55),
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
        child,
      ],
    );
  }
}
