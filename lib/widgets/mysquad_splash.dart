import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

class MySquadSplash extends StatefulWidget {
  final VoidCallback onComplete;
  const MySquadSplash({super.key, required this.onComplete});

  @override
  State<MySquadSplash> createState() => _MySquadSplashState();
}

class _MySquadSplashState extends State<MySquadSplash>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  String _loadingText = "Joining the Squad...";

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 120),
    )..repeat();

    _startTextSequence();
  }

  bool _completed = false;

  void _startTextSequence() async {
    const List<String> texts = [
      "Joining the Squad...",
      "Syncing with Friends...",
      "Welcome to the Squad.",
    ];

    for (final String text in texts) {
      if (!mounted) return;
      setState(() => _loadingText = text);
      await Future.delayed(const Duration(milliseconds: 430));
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
    } else if (!_animController.isAnimating) {
      _animController.repeat();
    }
  }

  @override
  void dispose() {
    _animController.dispose();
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
      body: Stack(
        children: [
          // 1. Full-screen Vertical Gradient Background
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
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
              child: Container(
                width: size.width * 0.65,
                height: size.width * 0.65,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF2DD4E8).withValues(alpha: 0.16),
                ),
              ),
            ),
          ),
          Positioned(
            top: size.height * 0.35,
            right: -size.width * 0.20,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
              child: Container(
                width: size.width * 0.70,
                height: size.width * 0.70,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.14),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: size.height * 0.10,
            left: -size.width * 0.15,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
              child: Container(
                width: size.width * 0.60,
                height: size.width * 0.60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF4F46E5).withValues(alpha: 0.18),
                ),
              ),
            ),
          ),

          // 3. Main Continuous Animation Loop Engine
          AnimatedBuilder(
            animation: _animController,
            builder: (context, _) {
              final double t = _animController.value * 120.0; // Elapsed seconds

              // 9s floating tile loop animation (12px float, 10-deg rotation)
              final double floatCycle = (t % 9.0) / 9.0 * 2 * math.pi;
              final double tileDy = math.sin(floatCycle) * 12.0;
              final double tileAngle =
                  math.sin(floatCycle) * (10.0 * math.pi / 180.0);

              return Stack(
                children: [
                  // 8 Twinkling Stars
                  CustomPaint(
                    size: Size.infinite,
                    painter: TwinkleStarsPainter(elapsedSeconds: t),
                  ),

                  // 4 Floating Translucent Tiles
                  _buildFloatingTile(
                    left: size.width * 0.08,
                    top: size.height * 0.38 + tileDy,
                    size: 40,
                    angle: tileAngle,
                  ),
                  _buildFloatingTile(
                    left: size.width * 0.10,
                    top: size.height * 0.62 - tileDy,
                    size: 30,
                    angle: -tileAngle,
                  ),
                  _buildFloatingTile(
                    right: size.width * 0.08,
                    top: size.height * 0.32 - tileDy,
                    size: 44,
                    angle: tileAngle * 0.8,
                  ),
                  _buildFloatingTile(
                    right: size.width * 0.06,
                    top: size.height * 0.60 + tileDy,
                    size: 48,
                    angle: -tileAngle * 0.9,
                  ),
                ],
              );
            },
          ),

          // 4. Crescent Moon (Top Centre, 112x112, below status bar)
          Positioned(
            top: topPad + (compact ? 8 : 28),
            left: (size.width - 112) / 2,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Soft Amber Glow behind moon
                Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFCD980).withValues(alpha: 0.25),
                        blurRadius: 40,
                        spreadRadius: 10,
                      ),
                    ],
                  ),
                ),
                // Crescent Moon Custom Paint
                const CustomPaint(
                  size: Size(112, 112),
                  painter: CrescentMoonPainter(),
                ),
              ],
            ),
          ),

          // 5. Main Stage (Floating Stat Chips + Mascots + Title + Loader)
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _animController,
                builder: (context, _) {
                  final double t = _animController.value * 120.0;

                  // Mascot bobbing durations & phases
                  final double dyTealo = math.sin(t * 2 * math.pi / 4.0) * 10.0;
                  final double dyBerry =
                      math.sin((t + 0.8) * 2 * math.pi / 3.4) * 10.0;
                  final double dySunny =
                      math.sin((t + 1.6) * 2 * math.pi / 3.8) * 10.0;

                  // Eye blink progress (~every 5s, 200ms duration)
                  double blinkProgress = 0.0;
                  final double blinkTime = t % 5.0;
                  if (blinkTime < 0.2) {
                    blinkProgress = math.sin(blinkTime / 0.2 * math.pi);
                  }

                  // Floating chip bobbing
                  final double dyStreak =
                      math.sin((t + 0.3) * 2 * math.pi / 3.6) * 6.0;
                  final double dyRank =
                      math.sin((t + 1.2) * 2 * math.pi / 4.2) * 6.0;
                  final double dyPoints =
                      math.sin((t + 2.1) * 2 * math.pi / 3.2) * 6.0;

                  // Loader animated progress (8% -> 64% loop)
                  final double loaderProgress =
                      reduce ? 0.62 : 0.08 + 0.56 * ((t % 3.0) / 3.0);

                  return Column(
                    children: [
                      SizedBox(
                        height: topPad +
                            (compact
                                ? 96.0
                                : math.max(136.0, size.height * 0.19)),
                      ),

                      // Stat Chips & Mascots Responsive Stage
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.center,
                              children: [
                                // Floating Stat Chip: Top-Left (Streak)
                                if (!compact)
                                  Positioned(
                                    top: 10 + dyStreak,
                                    left: 16,
                                    child: _buildGlassChip(
                                      emoji: "🔥",
                                      emojiAccent: const Color(0xFFFF6B00),
                                      title: "1 day streak",
                                      subtitle: "active",
                                    ),
                                  ),

                                // Floating Stat Chip: Top-Right (#1 Spot)
                                if (!compact)
                                  Positioned(
                                    top: 74 + dyRank,
                                    right: 16,
                                    child: _buildGlassChip(
                                      emoji: "👑",
                                      emojiAccent: const Color(0xFFFFD700),
                                      title: "#1 Spot",
                                      subtitle: "community",
                                    ),
                                  ),

                                // Mascot Trio Stage (Scaled Responsively)
                                Positioned(
                                  top: compact ? 0 : 28,
                                  bottom: compact ? 4 : 40,
                                  child: FittedBox(
                                    fit: BoxFit.contain,
                                    child: SizedBox(
                                      width: 360,
                                      height: 250,
                                      child: Stack(
                                        clipBehavior: Clip.none,
                                        alignment: Alignment.center,
                                        children: [
                                          // Soft Teal Ellipse Glow under all 3 mascots
                                          Positioned(
                                            bottom: 0,
                                            child: Container(
                                              width: 310,
                                              height: 40,
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(100),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color:
                                                        const Color(0xFF2DD4BF)
                                                            .withValues(
                                                                alpha: 0.20),
                                                    blurRadius: 36,
                                                    spreadRadius: 10,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),

                                          // Left Mascot: Berry (~116 wide, round)
                                          Positioned(
                                            left: 10,
                                            top: 100 + dyBerry,
                                            child: MascotBerryWidget(
                                              width: 116,
                                              height: 116,
                                              blinkProgress: blinkProgress,
                                            ),
                                          ),

                                          // Right Mascot: Sunny (~104 wide, round)
                                          Positioned(
                                            right: 14,
                                            top: 115 + dySunny,
                                            child: MascotSunnyWidget(
                                              width: 104,
                                              height: 104,
                                              blinkProgress: blinkProgress,
                                            ),
                                          ),

                                          // Center Leader Mascot: Tealo (~190 wide, 230 tall egg)
                                          Positioned(
                                            left: 85,
                                            top: 0 + dyTealo,
                                            child: MascotTealoWidget(
                                              width: 190,
                                              height: 230,
                                              blinkProgress: blinkProgress,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),

                                // Floating Stat Chip: Bottom Center (+2 pts)
                                if (!compact)
                                  Positioned(
                                    bottom: 0 + dyPoints,
                                    child: _buildGlassChip(
                                      emoji: "✨",
                                      emojiAccent: const Color(0xFF5EEAD4),
                                      title: "+2 pts",
                                      subtitle: "squad bonus",
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),

                      SizedBox(height: compact ? 4 : 12),

                      // 6. Title Section ("MY SQUAD" + Tagline)
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white,
                            Color(0xFFA5F3FC),
                          ],
                        ).createShader(bounds),
                        child: Text(
                          "MY SQUAD",
                          style: TextStyle(
                            fontSize: compact ? 32 : 42,
                            fontWeight: FontWeight.w800,
                            letterSpacing: compact ? 3.0 : 4.0,
                            color: Colors.white,
                            shadows: [
                              Shadow(
                                color: const Color(0xFF2DD4E8)
                                    .withValues(alpha: 0.35),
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
                          style: TextStyle(
                            color:
                                const Color(0xFFA5F3FC).withValues(alpha: 0.85),
                            fontSize: 14,
                            letterSpacing: 0.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),

                      SizedBox(height: compact ? 14 : 28),

                      // 7. Bottom Loader Bar & Subtext Label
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
                            // 8-tall pill track with gradient fill & teal glow
                            Container(
                              height: 8,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: loaderProgress.clamp(0.08, 1.0),
                                child: Container(
                                  height: 8,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(4),
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFF5FE3F2),
                                        Color(0xFF2DD4BF),
                                        Color(0xFFF5B04C),
                                      ],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF5EEAD4)
                                            .withValues(alpha: 0.60),
                                        blurRadius: 8,
                                        spreadRadius: 1,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              "GATHERING THE SQUAD…",
                              style: TextStyle(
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
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Floating translucent rounded square tile builder
  Widget _buildFloatingTile({
    double? left,
    double? top,
    double? right,
    double? bottom,
    required double size,
    required double angle,
  }) {
    return Positioned(
      left: left,
      top: top,
      right: right,
      bottom: bottom,
      child: Transform.rotate(
        angle: angle,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * 0.28),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.18),
              width: 1.0,
            ),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.18),
                Colors.white.withValues(alpha: 0.02),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Glassmorphic Floating Stat Chip Builder
  Widget _buildGlassChip({
    required String emoji,
    required Color emojiAccent,
    required String title,
    required String subtitle,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: Colors.white.withValues(alpha: 0.20), width: 1.0),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.14),
                Colors.white.withValues(alpha: 0.04),
              ],
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: emojiAccent.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    emoji,
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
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
          (0.2 + 0.8 * (0.5 + 0.5 * math.sin(cycle * 2 * math.pi)))
              .clamp(0.2, 1.0);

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
      ..addOval(Rect.fromCircle(
        center: Offset(center.dx - radius * 0.40, center.dy - radius * 0.12),
        radius: radius * 0.95,
      ));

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
        colors: [
          Color(0xFFFFFBE0),
          Color(0xFFFCD980),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(crescentPath, fillPaint);

    // 3. Three faint crater dots (#E8C35F at 50%) clipped inside crescent
    canvas.save();
    canvas.clipPath(crescentPath);

    final Paint craterPaint = Paint()
      ..color = const Color(0xFFE8C35F).withValues(alpha: 0.50)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(
        Offset(size.width * 0.54, size.height * 0.38), 6.5, craterPaint);
    canvas.drawCircle(
        Offset(size.width * 0.64, size.height * 0.60), 8.0, craterPaint);
    canvas.drawCircle(
        Offset(size.width * 0.48, size.height * 0.74), 5.0, craterPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Widget for Center Leader Mascot "Tealo" - Perfectly Round Teal Mascot
class MascotTealoWidget extends StatelessWidget {
  final double width;
  final double height;
  final double blinkProgress;

  const MascotTealoWidget({
    super.key,
    required this.width,
    required this.height,
    required this.blinkProgress,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: MascotTealoPainter(blinkProgress: blinkProgress),
      ),
    );
  }
}

class MascotTealoPainter extends CustomPainter {
  final double blinkProgress;
  MascotTealoPainter({required this.blinkProgress});

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double centerY = h * 0.52;

    // 1. Black 30% Elliptical Ground Shadow
    final shadowPaint = Paint()..color = Colors.black.withValues(alpha: 0.30);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.92),
        width: w * 0.65,
        height: 16,
      ),
      shadowPaint,
    );

    // 2. Perfect Circle Body with Gradient (#5EEAD4 -> #2DD4BF -> #14B8A6)
    final double bodyRadius = w * 0.42;
    final Offset bodyCenter = Offset(w * 0.50, centerY);

    final bodyPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.3, -0.3),
        radius: 0.8,
        colors: [
          Color(0xFF5EEAD4),
          Color(0xFF2DD4BF),
          Color(0xFF14B8A6),
        ],
        stops: [0.0, 0.5, 1.0],
      ).createShader(Rect.fromCircle(center: bodyCenter, radius: bodyRadius));

    canvas.drawCircle(bodyCenter, bodyRadius, bodyPaint);

    // 3. Glossy White Highlight (top-left shine)
    final highlightPaint = Paint()..color = Colors.white.withValues(alpha: 0.5);
    canvas.save();
    canvas.translate(w * 0.33, centerY - bodyRadius * 0.35);
    canvas.rotate(-0.3);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset.zero,
          width: bodyRadius * 0.65,
          height: bodyRadius * 0.25),
      highlightPaint,
    );
    canvas.restore();

    // 4. Yellow Antenna Ball on Top
    final antennaPaint = Paint()..color = const Color(0xFFFFD23F);
    canvas.drawCircle(
        Offset(w * 0.50, centerY - bodyRadius - 8), 9.0, antennaPaint);
    final antennaShine = Paint()..color = Colors.white.withValues(alpha: 0.6);
    canvas.drawCircle(
        Offset(w * 0.48, centerY - bodyRadius - 10), 3.5, antennaShine);

    // 5. Large Adorable Eyes (White with dark pupils)
    final double eyeY = centerY - bodyRadius * 0.08;
    final double eyeSpacing = bodyRadius * 0.42;

    _drawMascotEye(
      canvas,
      center: Offset(w * 0.50 - eyeSpacing, eyeY),
      eyeRadius: 16.0,
      pupilRadius: 9.0,
      blinkProgress: blinkProgress,
    );

    _drawMascotEye(
      canvas,
      center: Offset(w * 0.50 + eyeSpacing, eyeY),
      eyeRadius: 16.0,
      pupilRadius: 9.0,
      blinkProgress: blinkProgress,
    );

    // 6. Pink Blush Cheeks (circular)
    final blushPaint = Paint()
      ..color = const Color(0xFFFF9DB5).withValues(alpha: 0.65);
    canvas.drawCircle(
        Offset(w * 0.50 - bodyRadius * 0.65, centerY + bodyRadius * 0.15),
        8.0,
        blushPaint);
    canvas.drawCircle(
        Offset(w * 0.50 + bodyRadius * 0.65, centerY + bodyRadius * 0.15),
        8.0,
        blushPaint);

    // 7. Happy Smile
    final mouthPaint = Paint()
      ..color = const Color(0xFF0B6B64)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;
    final Path mouthPath = Path()
      ..moveTo(w * 0.50 - bodyRadius * 0.25, centerY + bodyRadius * 0.12)
      ..quadraticBezierTo(w * 0.50, centerY + bodyRadius * 0.32,
          w * 0.50 + bodyRadius * 0.25, centerY + bodyRadius * 0.12);
    canvas.drawPath(mouthPath, mouthPaint);
  }

  @override
  bool shouldRepaint(MascotTealoPainter oldDelegate) =>
      oldDelegate.blinkProgress != blinkProgress;
}

/// Widget for Left Mascot "Berry" - Perfectly Round Coral/Pink Mascot
class MascotBerryWidget extends StatelessWidget {
  final double width;
  final double height;
  final double blinkProgress;

  const MascotBerryWidget({
    super.key,
    required this.width,
    required this.height,
    required this.blinkProgress,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: MascotBerryPainter(blinkProgress: blinkProgress),
      ),
    );
  }
}

class MascotBerryPainter extends CustomPainter {
  final double blinkProgress;
  MascotBerryPainter({required this.blinkProgress});

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double centerY = h * 0.54;

    // 1. Black 30% Elliptical Ground Shadow
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.50, h * 0.92), width: w * 0.72, height: 14),
      Paint()..color = Colors.black.withValues(alpha: 0.30),
    );

    // 2. Perfect Circle Body with Gradient (#FF9DB5 -> #FF6B8A -> #E8445A)
    final double bodyRadius = w * 0.40;
    final Offset bodyCenter = Offset(w * 0.50, centerY);

    final bodyPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.3, -0.3),
        radius: 0.8,
        colors: [
          Color(0xFFFF9DB5),
          Color(0xFFFF6B8A),
          Color(0xFFE8445A),
        ],
        stops: [0.0, 0.5, 1.0],
      ).createShader(Rect.fromCircle(center: bodyCenter, radius: bodyRadius));

    canvas.drawCircle(bodyCenter, bodyRadius, bodyPaint);

    // 3. Glossy White Highlight (top-left shine)
    final highlightPaint = Paint()..color = Colors.white.withValues(alpha: 0.5);
    canvas.save();
    canvas.translate(w * 0.32, centerY - bodyRadius * 0.35);
    canvas.rotate(-0.3);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset.zero,
          width: bodyRadius * 0.60,
          height: bodyRadius * 0.22),
      highlightPaint,
    );
    canvas.restore();

    // 4. Large Adorable Eyes
    final double eyeY = centerY - bodyRadius * 0.08;
    final double eyeSpacing = bodyRadius * 0.45;

    _drawMascotEye(
      canvas,
      center: Offset(w * 0.50 - eyeSpacing, eyeY),
      eyeRadius: 13.0,
      pupilRadius: 7.5,
      blinkProgress: blinkProgress,
    );

    _drawMascotEye(
      canvas,
      center: Offset(w * 0.50 + eyeSpacing, eyeY),
      eyeRadius: 13.0,
      pupilRadius: 7.5,
      blinkProgress: blinkProgress,
    );

    // 5. Pink Blush Cheeks (circular)
    final blushPaint = Paint()
      ..color = const Color(0xFFFF5A82).withValues(alpha: 0.6);
    canvas.drawCircle(
        Offset(w * 0.50 - bodyRadius * 0.70, centerY + bodyRadius * 0.18),
        6.5,
        blushPaint);
    canvas.drawCircle(
        Offset(w * 0.50 + bodyRadius * 0.70, centerY + bodyRadius * 0.18),
        6.5,
        blushPaint);

    // 6. Happy Smile
    final mouthPaint = Paint()
      ..color = const Color(0xFF8B1538)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    final Path mouthPath = Path()
      ..moveTo(w * 0.50 - bodyRadius * 0.25, centerY + bodyRadius * 0.15)
      ..quadraticBezierTo(w * 0.50, centerY + bodyRadius * 0.33,
          w * 0.50 + bodyRadius * 0.25, centerY + bodyRadius * 0.15);
    canvas.drawPath(mouthPath, mouthPaint);
  }

  @override
  bool shouldRepaint(MascotBerryPainter oldDelegate) =>
      oldDelegate.blinkProgress != blinkProgress;
}

/// Widget for Right Mascot "Sunny" - Perfectly Round Yellow/Gold Mascot
class MascotSunnyWidget extends StatelessWidget {
  final double width;
  final double height;
  final double blinkProgress;

  const MascotSunnyWidget({
    super.key,
    required this.width,
    required this.height,
    required this.blinkProgress,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: MascotSunnyPainter(blinkProgress: blinkProgress),
      ),
    );
  }
}

class MascotSunnyPainter extends CustomPainter {
  final double blinkProgress;
  MascotSunnyPainter({required this.blinkProgress});

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double centerY = h * 0.54;

    // 1. Black 30% Elliptical Ground Shadow
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.50, h * 0.92), width: w * 0.70, height: 13),
      Paint()..color = Colors.black.withValues(alpha: 0.30),
    );

    // 2. Perfect Circle Body with Gradient (#FFF0A0 -> #FFD23F -> #F5A524)
    final double bodyRadius = w * 0.38;
    final Offset bodyCenter = Offset(w * 0.50, centerY);

    final bodyPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.3, -0.3),
        radius: 0.8,
        colors: [
          Color(0xFFFFF0A0),
          Color(0xFFFFD23F),
          Color(0xFFF5A524),
        ],
        stops: [0.0, 0.5, 1.0],
      ).createShader(Rect.fromCircle(center: bodyCenter, radius: bodyRadius));

    canvas.drawCircle(bodyCenter, bodyRadius, bodyPaint);

    // 3. Glossy White Highlight (top-left shine)
    final highlightPaint = Paint()..color = Colors.white.withValues(alpha: 0.5);
    canvas.save();
    canvas.translate(w * 0.32, centerY - bodyRadius * 0.35);
    canvas.rotate(-0.3);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset.zero,
          width: bodyRadius * 0.58,
          height: bodyRadius * 0.20),
      highlightPaint,
    );
    canvas.restore();

    // 4. Large Adorable Eyes
    final double eyeY = centerY - bodyRadius * 0.08;
    final double eyeSpacing = bodyRadius * 0.45;

    _drawMascotEye(
      canvas,
      center: Offset(w * 0.50 - eyeSpacing, eyeY),
      eyeRadius: 12.0,
      pupilRadius: 7.0,
      blinkProgress: blinkProgress,
    );

    _drawMascotEye(
      canvas,
      center: Offset(w * 0.50 + eyeSpacing, eyeY),
      eyeRadius: 12.0,
      pupilRadius: 7.0,
      blinkProgress: blinkProgress,
    );

    // 5. Orange Blush Cheeks (circular)
    final blushPaint = Paint()
      ..color = const Color(0xFFF97316).withValues(alpha: 0.55);
    canvas.drawCircle(
        Offset(w * 0.50 - bodyRadius * 0.70, centerY + bodyRadius * 0.18),
        6.0,
        blushPaint);
    canvas.drawCircle(
        Offset(w * 0.50 + bodyRadius * 0.70, centerY + bodyRadius * 0.18),
        6.0,
        blushPaint);

    // 6. Happy Smile
    final mouthPaint = Paint()
      ..color = const Color(0xFF7C4A00)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    final Path mouthPath = Path()
      ..moveTo(w * 0.50 - bodyRadius * 0.25, centerY + bodyRadius * 0.15)
      ..quadraticBezierTo(w * 0.50, centerY + bodyRadius * 0.33,
          w * 0.50 + bodyRadius * 0.25, centerY + bodyRadius * 0.15);
    canvas.drawPath(mouthPath, mouthPaint);
  }

  @override
  bool shouldRepaint(MascotSunnyPainter oldDelegate) =>
      oldDelegate.blinkProgress != blinkProgress;
}

/// Helper function to draw Mascot Eyes (White background, Navy #1A1440 pupil, 2 White highlights)
void _drawMascotEye(
  Canvas canvas, {
  required Offset center,
  required double eyeRadius,
  required double pupilRadius,
  required double blinkProgress,
}) {
  final double eyeScaleY = (1.0 - (blinkProgress * 0.9)).clamp(0.10, 1.0);

  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(1.0, eyeScaleY);

  if (eyeScaleY > 0.25) {
    // White eye background
    canvas.drawCircle(Offset.zero, eyeRadius, Paint()..color = Colors.white);

    // Navy #1A1440 pupil offset slightly down-right
    final Offset pupilOffset = Offset(pupilRadius * 0.15, pupilRadius * 0.15);
    final pupilPaint = Paint()..color = const Color(0xFF1A1440);
    canvas.drawCircle(pupilOffset, pupilRadius, pupilPaint);

    // Two White Highlights per pupil
    final highlight1 = Offset(pupilOffset.dx - pupilRadius * 0.35,
        pupilOffset.dy - pupilRadius * 0.35);
    final highlight2 = Offset(pupilOffset.dx + pupilRadius * 0.35,
        pupilOffset.dy + pupilRadius * 0.35);

    canvas.drawCircle(
        highlight1, pupilRadius * 0.32, Paint()..color = Colors.white);
    canvas.drawCircle(
        highlight2, pupilRadius * 0.18, Paint()..color = Colors.white);
  } else {
    // Closed happy eye stroke
    final linePaint = Paint()
      ..color = const Color(0xFF1A1440)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    final Path eyeArc = Path()
      ..moveTo(-eyeRadius * 0.7, 0)
      ..quadraticBezierTo(0, eyeRadius * 0.6, eyeRadius * 0.7, 0);
    canvas.drawPath(eyeArc, linePaint);
  }

  canvas.restore();
}
