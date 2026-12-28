import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_typography.dart';

/// One tile slot inside the mosaic stage: where a tile sits, how it is
/// rotated (radians) and how big it is.
class _TileSlot {
  final double left;
  final double top;
  final double rotation;
  final double scale;

  const _TileSlot(this.left, this.top, this.rotation, this.scale);
}

class MySquadSplash extends StatefulWidget {
  final VoidCallback onComplete;
  const MySquadSplash({super.key, required this.onComplete});

  @override
  State<MySquadSplash> createState() => _MySquadSplashState();
}

class _MySquadSplashState extends State<MySquadSplash>
    with TickerProviderStateMixin {
  late final AnimationController _animController;
  late final AnimationController _enterController;
  late final Animation<double> _enterOpacity;
  Timer? _shuffleTimer;
  int _layoutIndex = 0;
  String _loadingText = "Joining the Squad...";

  /// Stage design size (logical px). The stage is scaled to fit the screen.
  static const double _stageWidth = 360;
  static const double _stageHeight = 310;
  static const double _tileSize = 92;
  static const Duration _shuffleDuration = Duration(milliseconds: 750);
  static const Curve _shuffleCurve = Curves.easeInOutCubic;

  /// 4 balanced preset layouts for the 5 glass tiles.
  /// Order matches the tiles: 0 gold, 1 cyan, 2 cyan (center), 3 gold, 4 cyan.
  static const List<List<_TileSlot>> _layouts = [
    // Layout 0 (reference): two up, centre in front, two down.
    [
      _TileSlot(72, 26, -0.10, 0.96),
      _TileSlot(178, 22, 0.08, 0.94),
      _TileSlot(128, 86, -0.03, 1.06),
      _TileSlot(70, 126, 0.07, 0.98),
      _TileSlot(178, 136, -0.06, 1.00),
    ],
    // Layout 1: top pair trade with the bottom pair.
    [
      _TileSlot(78, 122, 0.09, 0.98),
      _TileSlot(172, 132, -0.07, 1.00),
      _TileSlot(124, 88, 0.05, 1.04),
      _TileSlot(182, 24, -0.08, 0.96),
      _TileSlot(72, 30, 0.10, 0.94),
    ],
    // Layout 2: left and right columns trade places.
    [
      _TileSlot(180, 26, 0.06, 0.95),
      _TileSlot(70, 32, -0.09, 0.97),
      _TileSlot(128, 84, 0.03, 1.08),
      _TileSlot(176, 138, 0.08, 0.98),
      _TileSlot(74, 130, -0.05, 0.96),
    ],
    // Layout 3: diagonal trade around the centre tile.
    [
      _TileSlot(178, 128, -0.08, 1.00),
      _TileSlot(76, 124, 0.10, 0.97),
      _TileSlot(122, 90, -0.05, 1.04),
      _TileSlot(70, 28, -0.06, 0.95),
      _TileSlot(176, 24, 0.07, 0.96),
    ],
  ];

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 120),
    )..repeat();

    // Soft entrance from the native launch screen (#05080F) into the
    // Midnight Aurora gradient, so the handoff has no hard cut.
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _enterOpacity = CurvedAnimation(
      parent: _enterController,
      curve: Curves.easeOut,
    );
    _enterController.forward();

    // Gentle shuffle: step to the next preset every 1.8 seconds.
    _shuffleTimer = Timer.periodic(const Duration(milliseconds: 1800), (_) {
      if (!mounted) return;
      if (AppMotion.reduceMotion(context)) return;
      setState(() {
        _layoutIndex = (_layoutIndex + 1) % _layouts.length;
      });
    });

    _startTextSequence();
  }

  bool _completed = false;

  void _startTextSequence() async {
    const List<String> texts = [
      "Joining the Squad...",
      "Syncing with Friends...",
      "Welcome to the Squad.",
    ];

    final Stopwatch watch = Stopwatch()..start();
    for (final String text in texts) {
      if (!mounted) return;
      setState(() => _loadingText = text);
      await Future.delayed(const Duration(milliseconds: 430));
    }

    // Hold the splash long enough to show one mosaic shuffle (1.8s trigger
    // plus the 750ms move).
    const int minimumSplashMs = 2600;
    final int remaining = minimumSplashMs - watch.elapsedMilliseconds;
    if (remaining > 0) {
      await Future.delayed(Duration(milliseconds: remaining));
    }

    if (!mounted || _completed) return;
    _completed = true;
    widget.onComplete();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduceMotion(context)) {
      _animController.stop();
      _animController.value = 0;
      _enterController.value = 1;
    } else if (!_animController.isAnimating) {
      _animController.repeat();
    }
  }

  @override
  void dispose() {
    _shuffleTimer?.cancel();
    _animController.dispose();
    _enterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = media.size;
    final bool compact = size.height < 640 || size.width > size.height;
    final double topPad = media.padding.top;
    final double bottomPad = media.padding.bottom;
    final bool reduce = AppMotion.reduceMotion(context);

    return Scaffold(
      backgroundColor: const Color(0xFF05080F),
      body: FadeTransition(
        opacity: _enterOpacity,
        child: Stack(
          children: [
            // 1. Midnight Aurora vertical gradient background.
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFF0C1C35), // Top
                      Color(0xFF101430), // Middle
                      Color(0xFF05080F), // Bottom
                    ],
                    stops: [0.0, 0.5, 1.0],
                  ),
                ),
              ),
            ),

            // 2. Three soft aurora glow circles.
            Positioned(
              top: size.height * 0.05,
              left: -size.width * 0.15,
              child: _glowOrb(
                diameter: size.width * 0.65,
                color: const Color(0xFF2DD4E8).withValues(alpha: 0.14),
              ),
            ),
            Positioned(
              top: size.height * 0.35,
              right: -size.width * 0.20,
              child: _glowOrb(
                diameter: size.width * 0.70,
                color: const Color(0xFF8B5CF6).withValues(alpha: 0.10),
              ),
            ),
            Positioned(
              bottom: size.height * 0.10,
              left: -size.width * 0.15,
              child: _glowOrb(
                diameter: size.width * 0.60,
                color: const Color(0xFF4F46E5).withValues(alpha: 0.14),
              ),
            ),

            // 3. Twinkling stars.
            Positioned.fill(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _animController,
                  builder: (context, _) {
                    final double t = _animController.value * 120.0;
                    return CustomPaint(
                      size: Size.infinite,
                      painter: TwinkleStarsPainter(elapsedSeconds: t),
                    );
                  },
                ),
              ),
            ),

            // 4. Crescent moon, top centre, below the status bar.
            Positioned(
              top: topPad + (compact ? 8 : 28),
              left: (size.width - 112) / 2,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(
                            0xFFFCD980,
                          ).withValues(alpha: 0.25),
                          blurRadius: 40,
                          spreadRadius: 10,
                        ),
                      ],
                    ),
                  ),
                  const CustomPaint(
                    size: Size(112, 112),
                    painter: CrescentMoonPainter(),
                  ),
                ],
              ),
            ),

            // 5. Main stage: mosaic cluster, floating pills, title and loader.
            Positioned.fill(
              child: RepaintBoundary(
                child: Column(
                  children: [
                    SizedBox(
                      height:
                          topPad +
                          (compact
                              ? 96.0
                              : math.max(136.0, size.height * 0.19)),
                    ),

                    // Glass mosaic cluster + floating status pills.
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: FittedBox(
                            fit: BoxFit.contain,
                            child: SizedBox(
                              width: _stageWidth,
                              height: _stageHeight,
                              child: _buildStage(),
                            ),
                          ),
                        ),
                      ),
                    ),

                    SizedBox(height: compact ? 4 : 12),

                    // 6. Title and subtitle.
                    ShaderMask(
                      shaderCallback: (bounds) => const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.white, Color(0xFFA5F3FC)],
                      ).createShader(bounds),
                      child: Text(
                        "MY SQUAD",
                        style: TextStyle(
                          fontFamily: AppFonts.display,
                          fontSize: compact ? 32 : 42,
                          fontWeight: FontWeight.w800,
                          letterSpacing: compact ? 3.0 : 4.0,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                              color: const Color(
                                0xFF2DD4E8,
                              ).withValues(alpha: 0.35),
                              blurRadius: 22,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        _loadingText,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: AppFonts.body,
                          color: AppColors.iceCyan,
                          fontSize: 15,
                          letterSpacing: 0.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                    SizedBox(height: compact ? 14 : 28),

                    // 7. Loading bar and tracked caption.
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        compact ? 28 : 40,
                        0,
                        compact ? 28 : 40,
                        bottomPad + (compact ? 12 : 24),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedBuilder(
                            animation: _animController,
                            builder: (context, _) {
                              final double t = _animController.value * 120.0;
                              final double loaderProgress = reduce
                                  ? 0.22
                                  : 0.08 + 0.56 * ((t % 3.0) / 3.0);
                              return Container(
                                height: 4,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: loaderProgress.clamp(0.08, 1.0),
                                  child: Container(
                                    height: 4,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(2),
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF5FE3F2),
                                          AppColors.mintAccent,
                                        ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppColors.mintAccent
                                              .withValues(alpha: 0.55),
                                          blurRadius: 8,
                                          spreadRadius: 1,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            "GATHERING THE SQUAD...",
                            style: TextStyle(
                              fontFamily: AppFonts.body,
                              color: AppColors.textSecondary,
                              fontSize: 11,
                              letterSpacing: 2.2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _glowOrb({required double diameter, required Color color}) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
    );
  }

  /// Glass mosaic cluster with the three floating status pills above it.
  Widget _buildStage() {
    final List<_TileSlot> slots = _layouts[_layoutIndex];

    // Draw order: back tiles first, the centre tile in front.
    const List<int> zOrder = [1, 0, 3, 4, 2];

    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final int i in zOrder)
          AnimatedPositioned(
            key: ValueKey('splash-tile-$i'),
            duration: _shuffleDuration,
            curve: _shuffleCurve,
            left: slots[i].left,
            top: slots[i].top,
            width: _tileSize,
            height: _tileSize,
            child: AnimatedRotation(
              duration: _shuffleDuration,
              curve: _shuffleCurve,
              turns: slots[i].rotation / (2 * math.pi),
              child: AnimatedScale(
                duration: _shuffleDuration,
                curve: _shuffleCurve,
                scale: slots[i].scale,
                child: _GlassMosaicTile(gold: i == 0 || i == 3),
              ),
            ),
          ),

        // Floating status pills, above the tiles.
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _animController,
              builder: (context, _) {
                final double t = _animController.value * 120.0;
                final double dyStreak =
                    math.sin((t + 0.3) * 2 * math.pi / 3.6) * 5.0;
                final double dyRank =
                    math.sin((t + 1.2) * 2 * math.pi / 4.2) * 5.0;
                final double dyPoints =
                    math.sin((t + 2.1) * 2 * math.pi / 3.2) * 5.0;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      top: 26 + dyStreak,
                      child: const _StatusPill(
                        icon: Icons.local_fire_department_rounded,
                        iconColor: Color(0xFFFB923C),
                        title: "1 day streak",
                        subtitle: "active",
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 84 + dyRank,
                      child: const _StatusPill(
                        icon: Icons.star_rounded,
                        iconColor: Color(0xFFFACC15),
                        title: "#1 Spot",
                        subtitle: "community",
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 256 + dyPoints,
                      child: const Center(
                        child: _StatusPill(
                          icon: Icons.auto_awesome_rounded,
                          iconColor: AppColors.mintAccent,
                          title: "+2 pts",
                          subtitle: "squad bonus",
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Frosted glass rounded-square tile with a cyan or gold rim and a
/// diagonal specular sheen.
class _GlassMosaicTile extends StatelessWidget {
  final bool gold;
  const _GlassMosaicTile({required this.gold});

  @override
  Widget build(BuildContext context) {
    final Color rim = gold ? AppColors.goldAccent : AppColors.cyanAccent;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.card),
        boxShadow: [
          BoxShadow(
            color: rim.withValues(alpha: 0.16),
            blurRadius: 22,
            spreadRadius: -4,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.38),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(
                color: rim.withValues(alpha: 0.82),
                width: 1.4,
              ),
              gradient: const LinearGradient(
                begin: Alignment(-1.0, -1.0),
                end: Alignment(1.0, 1.0),
                stops: [0.0, 0.28, 0.52, 0.66, 1.0],
                colors: [
                  Color(0x38FFFFFF),
                  Color(0x12FFFFFF),
                  Color(0x08FFFFFF),
                  Color(0x14FFFFFF),
                  Color(0x08FFFFFF),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Frosted-glass status pill with a crisp vector icon.
class _StatusPill extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;

  const _StatusPill({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.20),
              width: 1.0,
            ),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.14),
                Colors.white.withValues(alpha: 0.04),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: iconColor),
              ),
              const SizedBox(width: 9),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: AppFonts.body,
                      color: Colors.white,
                      fontSize: 13,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontFamily: AppFonts.body,
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      height: 1.15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// CustomPainter for 8 Twinkling Stars
class TwinkleStarsPainter extends CustomPainter {
  final double elapsedSeconds;
  TwinkleStarsPainter({required this.elapsedSeconds});

  @override
  void paint(Canvas canvas, Size size) {
    final starOffsets = [
      Offset(size.width * 0.12, size.height * 0.15),
      Offset(size.width * 0.85, size.height * 0.10),
      Offset(size.width * 0.28, size.height * 0.28),
      Offset(size.width * 0.72, size.height * 0.32),
      Offset(size.width * 0.08, size.height * 0.52),
      Offset(size.width * 0.92, size.height * 0.58),
      Offset(size.width * 0.20, size.height * 0.78),
      Offset(size.width * 0.82, size.height * 0.82),
    ];

    for (int i = 0; i < starOffsets.length; i++) {
      final double cycle = ((elapsedSeconds + i * 0.375) % 3.0) / 3.0;
      final double opacity =
          (0.2 + 0.8 * (0.5 + 0.5 * math.sin(cycle * 2 * math.pi))).clamp(
            0.2,
            1.0,
          );

      final paint = Paint()
        ..color = Colors.white.withValues(alpha: opacity)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(starOffsets[i], 1.5, paint);
    }
  }

  @override
  bool shouldRepaint(TwinkleStarsPainter oldDelegate) => true;
}

/// CustomPainter for Crescent Moon (Top Centre, 112x112)
class CrescentMoonPainter extends CustomPainter {
  const CrescentMoonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double radius = size.width / 2;
    final Offset center = Offset(radius, radius);

    // 1. Crescent Path via PathOperation.difference
    final Path fullCircle = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));

    final Path cutoutCircle = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(center.dx - radius * 0.40, center.dy - radius * 0.12),
          radius: radius * 0.95,
        ),
      );

    final Path crescentPath = Path.combine(
      PathOperation.difference,
      fullCircle,
      cutoutCircle,
    );

    // 2. Radial Gradient Fill (#FFFBE0 -> #FCD980)
    final Paint fillPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.2, -0.2),
        radius: 0.85,
        colors: [Color(0xFFFFFBE0), Color(0xFFFCD980)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(crescentPath, fillPaint);

    // 3. Three faint crater dots (#E8C35F at 50%) clipped inside crescent
    canvas.save();
    canvas.clipPath(crescentPath);

    final Paint craterPaint = Paint()
      ..color = const Color(0xFFE8C35F).withValues(alpha: 0.50)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(
      Offset(size.width * 0.54, size.height * 0.38),
      6.5,
      craterPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.64, size.height * 0.60),
      8.0,
      craterPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.48, size.height * 0.74),
      5.0,
      craterPaint,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
