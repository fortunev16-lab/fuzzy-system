import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_chrome.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';

/// Squad Elite membership pass on the Me screen.
///
/// The card takes all its colours from the active [AppPalette], so it changes
/// with the theme. It tilts in 3D with a light shine when the Me tab opens and
/// when the user taps it.
class MembershipCard extends StatefulWidget {
  final String handle;
  final String referralCode;

  const MembershipCard({
    super.key,
    required this.handle,
    required this.referralCode,
  });

  @override
  State<MembershipCard> createState() => _MembershipCardState();
}

class _MembershipCardState extends State<MembershipCard>
    with SingleTickerProviderStateMixin {
  static const Duration _tiltDuration = Duration(milliseconds: 750);
  static const Duration _shineDuration = Duration(milliseconds: 650);

  late final AnimationController _controller;
  Timer? _entryTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _tiltDuration);
    AppChrome.currentTab.addListener(_onTabChanged);
    if (AppChrome.currentTab.value == 3) _scheduleEntry();
  }

  @override
  void dispose() {
    _entryTimer?.cancel();
    AppChrome.currentTab.removeListener(_onTabChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (AppChrome.currentTab.value == 3) {
      _scheduleEntry();
    } else {
      _entryTimer?.cancel();
      _entryTimer = null;
    }
  }

  /// Play once the Me tab transition ends and the card is fully visible.
  void _scheduleEntry() {
    _entryTimer?.cancel();
    _entryTimer = Timer(
      AppMotion.page + const Duration(milliseconds: 80),
      () {
        _entryTimer = null;
        if (!mounted) return;
        if (AppChrome.currentTab.value != 3) return;
        _play();
      },
    );
  }

  void _play() {
    if (AppMotion.reduceMotion(context)) return;
    _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette theme = AppPaletteScope.of(context);
    final BorderRadius radius = BorderRadius.circular(22);
    final String memberName = widget.handle.trim().isEmpty
        ? 'SQUAD MEMBER'
        : widget.handle.trim().toUpperCase();
    final String memberId =
        widget.referralCode.isNotEmpty ? widget.referralCode : '12_016';

    return GestureDetector(
      key: const ValueKey<String>('profile-membership-card'),
      behavior: HitTestBehavior.opaque,
      onTap: _play,
      child: AspectRatio(
        aspectRatio: 1.586,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double width = constraints.maxWidth;
            final double scale = (width / 360).clamp(0.82, 1.4);
            return AnimatedBuilder(
              animation: _controller,
              builder: (BuildContext context, Widget? _) {
                final double raw = _controller.value;
                final double t = Curves.easeOutCubic.transform(raw);
                final double envelope = math.sin(math.pi * t);
                final Matrix4 matrix = Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateX(-0.14 * envelope)
                  ..rotateY(0.20 * envelope);
                final double shine = (raw *
                        _tiltDuration.inMilliseconds /
                        _shineDuration.inMilliseconds)
                    .clamp(0.0, 1.0);
                return Transform(
                  alignment: Alignment.center,
                  transform: matrix,
                  child: _CardSurface(
                    theme: theme,
                    radius: radius,
                    scale: scale,
                    memberName: memberName,
                    memberId: memberId,
                    shine: shine,
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _CardSurface extends StatelessWidget {
  final AppPalette theme;
  final BorderRadius radius;
  final double scale;
  final String memberName;
  final String memberId;
  final double shine;

  const _CardSurface({
    required this.theme,
    required this.radius,
    required this.scale,
    required this.memberName,
    required this.memberId,
    required this.shine,
  });

  @override
  Widget build(BuildContext context) {
    final Color accent = theme.accent;
    final Color glowTop = theme.glowTop;
    final Color glowBottom = theme.glowBottom;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: glowTop.withValues(alpha: 0.26),
            blurRadius: 26,
            spreadRadius: -6,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.34),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            // 3-stop diagonal base gradient.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      theme.background[0],
                      theme.background[1],
                      theme.background[2],
                    ],
                    stops: const [0.0, 0.5, 1.0],
                  ),
                ),
              ),
            ),
            // Soft radial glow blooms: top-right and bottom-left.
            Positioned(
              right: -70,
              top: -80,
              child: IgnorePointer(
                child: Container(
                  width: 230 * scale,
                  height: 230 * scale,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        glowTop.withValues(alpha: 0.46),
                        glowTop.withValues(alpha: 0.14),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.5, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: -80,
              bottom: -100,
              child: IgnorePointer(
                child: Container(
                  width: 220 * scale,
                  height: 220 * scale,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        glowBottom.withValues(alpha: 0.30),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Brushed-metal micro-lines.
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _BrushedMetalPainter(scale: scale),
                ),
              ),
            ),
            // Etched 3x3 mosaic shards, anchored off the right edge.
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _MosaicMatrixPainter(accent: accent),
                ),
              ),
            ),
            // Luminous rim border.
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _RimPainter(accent: accent)),
              ),
            ),
            // Card content.
            Padding(
              padding: EdgeInsets.all(18 * scale),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SQUAD ELITE',
                              style: TextStyle(
                                color: accent,
                                fontSize: 11.5 * scale,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2.1 * scale,
                                height: 1.0,
                              ),
                            ),
                            SizedBox(height: 4.5 * scale),
                            Text(
                              'MEMBERSHIP PASS',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.72),
                                fontSize: 9.3 * scale,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.7 * scale,
                                height: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _MosaicCrest(accent: accent, scale: scale),
                    ],
                  ),
                  const Spacer(flex: 3),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _SmartChip(accent: accent, scale: scale),
                      const Spacer(),
                      _ContactlessMark(scale: scale),
                    ],
                  ),
                  const Spacer(flex: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      memberName,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        color: Colors.white,
                        fontSize: 25 * scale,
                        fontWeight: FontWeight.w800,
                        fontVariations: const [FontVariation('wght', 800)],
                        letterSpacing: -0.3 * scale,
                        height: 1.0,
                        shadows: [
                          Shadow(
                            color: Colors.black.withValues(alpha: 0.45),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 8 * scale),
                  Row(
                    children: [
                      _IdPill(
                        accent: accent,
                        code: memberId,
                        scale: scale,
                      ),
                      SizedBox(width: 10 * scale),
                      Text(
                        'SINCE 2026',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 9.3 * scale,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2 * scale,
                          height: 1.0,
                        ),
                      ),
                      const Spacer(),
                      _ElitePill(scale: scale),
                    ],
                  ),
                ],
              ),
            ),
            // Specular left-to-right shine sweep.
            if (shine > 0 && shine < 1)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _ShinePainter(
                      progress: shine,
                      accent: accent,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Small embossed 2x2 mosaic crest that replaces the old palette icon.
class _MosaicCrest extends StatelessWidget {
  final Color accent;
  final double scale;

  const _MosaicCrest({required this.accent, required this.scale});

  @override
  Widget build(BuildContext context) {
    final double cell = 8.5 * scale;
    final double gap = 2.5 * scale;
    Widget box({required bool accented}) {
      return Container(
        width: cell,
        height: cell,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(2.4 * scale),
          color: accented ? accent.withValues(alpha: 0.28) : Colors.transparent,
          border: Border.all(
            color: accented
                ? accent.withValues(alpha: 0.88)
                : Colors.white.withValues(alpha: 0.42),
            width: 0.9,
          ),
          boxShadow: accented
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.35),
                    blurRadius: 5 * scale,
                  ),
                ]
              : null,
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(top: 2 * scale, right: 2 * scale),
      child: Transform.rotate(
        angle: 6 * math.pi / 180,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                box(accented: true),
                SizedBox(width: gap),
                box(accented: false),
              ],
            ),
            SizedBox(height: gap),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                box(accented: false),
                SizedBox(width: gap),
                box(accented: true),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Brushed metal smart chip, tinted by the active theme accent.
class _SmartChip extends StatelessWidget {
  final Color accent;
  final double scale;

  const _SmartChip({required this.accent, required this.scale});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(34 * scale, 25 * scale),
      painter: _SmartChipPainter(accent: accent, scale: scale),
    );
  }
}

class _SmartChipPainter extends CustomPainter {
  final Color accent;
  final double scale;

  _SmartChipPainter({required this.accent, required this.scale});

  @override
  void paint(Canvas canvas, Size size) {
    final RRect body = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(4.6 * scale),
    );
    final Color light = Color.lerp(accent, Colors.white, 0.62)!;
    final Color deep = Color.lerp(accent, Colors.black, 0.34)!;
    final Paint fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [light, accent, deep],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(body, fill);

    // Brushed highlight along the top edge.
    final Paint highlight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = Colors.white.withValues(alpha: 0.55);
    canvas.drawLine(
      Offset(5 * scale, 1.2 * scale),
      Offset(size.width - 5 * scale, 1.2 * scale),
      highlight,
    );

    // Recessed inner border.
    final RRect inner = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        4 * scale,
        4 * scale,
        size.width - 8 * scale,
        size.height - 8 * scale,
      ),
      Radius.circular(2.6 * scale),
    );
    final Paint innerStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = Colors.black.withValues(alpha: 0.42);
    canvas.drawRRect(inner, innerStroke);
    final Paint innerGlow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = Colors.white.withValues(alpha: 0.30);
    canvas.drawRRect(
      inner.deflate(0.8),
      innerGlow,
    );

    // Center divider.
    final Paint divider = Paint()
      ..strokeWidth = 0.8
      ..color = Colors.black.withValues(alpha: 0.36);
    canvas.drawLine(
      Offset(size.width / 2, 4 * scale),
      Offset(size.width / 2, size.height - 4 * scale),
      divider,
    );
  }

  @override
  bool shouldRepaint(covariant _SmartChipPainter oldDelegate) {
    return oldDelegate.accent != accent || oldDelegate.scale != scale;
  }
}

/// Three subtle contactless wave arcs.
class _ContactlessMark extends StatelessWidget {
  final double scale;

  const _ContactlessMark({required this.scale});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(18 * scale, 20 * scale),
      painter: _ContactlessPainter(scale: scale),
    );
  }
}

class _ContactlessPainter extends CustomPainter {
  final double scale;

  _ContactlessPainter({required this.scale});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.4 * scale
      ..color = Colors.white.withValues(alpha: 0.68);
    final Offset origin = Offset(2 * scale, size.height / 2);
    for (final double radius in [5.0, 8.5, 12.0]) {
      canvas.drawArc(
        Rect.fromCircle(center: origin, radius: radius * scale),
        -math.pi / 4,
        math.pi / 2,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ContactlessPainter oldDelegate) {
    return oldDelegate.scale != scale;
  }
}

class _IdPill extends StatelessWidget {
  final Color accent;
  final String code;
  final double scale;

  const _IdPill({
    required this.accent,
    required this.code,
    required this.scale,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 9 * scale,
        vertical: 5 * scale,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(8 * scale),
        border: Border.all(
          color: accent.withValues(alpha: 0.46),
          width: 0.9,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.key_rounded, color: accent, size: 12 * scale),
          SizedBox(width: 5 * scale),
          Text(
            code,
            style: TextStyle(
              color: accent,
              fontSize: 11.5 * scale,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9 * scale,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

class _ElitePill extends StatelessWidget {
  final double scale;

  const _ElitePill({required this.scale});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 10 * scale,
        vertical: 5 * scale,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.36),
        borderRadius: BorderRadius.circular(9 * scale),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
          width: 0.8,
        ),
      ),
      child: Text(
        'ELITE',
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.86),
          fontSize: 9 * scale,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.3 * scale,
          height: 1.0,
        ),
      ),
    );
  }
}

/// Faint diagonal brushed-metal micro-lines across the card.
class _BrushedMetalPainter extends CustomPainter {
  final double scale;

  _BrushedMetalPainter({required this.scale});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 0.6;
    final double spacing = 4.5 * scale;
    for (double x = -size.height; x < size.width; x += spacing) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BrushedMetalPainter oldDelegate) {
    return oldDelegate.scale != scale;
  }
}

/// Etched 3x3 mosaic matrix, rotated -10 degrees and anchored off the right.
class _MosaicMatrixPainter extends CustomPainter {
  final Color accent;

  _MosaicMatrixPainter({required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double cell = h * 0.30;
    final double gap = h * 0.075;
    final double cellRadius = cell * 0.17;
    final double grid = cell * 3 + gap * 2;
    final Offset anchor = Offset(w - grid * 0.74, -h * 0.04);

    canvas.save();
    canvas.translate(anchor.dx, anchor.dy);
    canvas.rotate(-10 * math.pi / 180);

    for (int row = 0; row < 3; row++) {
      for (int col = 0; col < 3; col++) {
        final bool accented = (row + col).isEven;
        final Rect rect = Rect.fromLTWH(
          col * (cell + gap),
          row * (cell + gap),
          cell,
          cell,
        );
        final RRect rrect = RRect.fromRectAndRadius(
          rect,
          Radius.circular(cellRadius),
        );
        if (accented) {
          final Paint fill = Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                accent.withValues(alpha: 0.13),
                accent.withValues(alpha: 0.03),
              ],
            ).createShader(rect);
          canvas.drawRRect(rrect, fill);
        } else {
          canvas.drawRRect(
            rrect,
            Paint()..color = Colors.white.withValues(alpha: 0.025),
          );
        }
        final Paint stroke = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = accented
              ? accent.withValues(alpha: 0.40)
              : Colors.white.withValues(alpha: 0.13);
        canvas.drawRRect(rrect, stroke);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MosaicMatrixPainter oldDelegate) {
    return oldDelegate.accent != accent;
  }
}

/// 1px gradient rim: brighter top-left in the accent, dark bottom-right.
class _RimPainter extends CustomPainter {
  final Color accent;

  _RimPainter({required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final RRect rrect = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      const Radius.circular(22),
    );
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(accent, Colors.white, 0.35)!.withValues(alpha: 0.88),
          accent.withValues(alpha: 0.38),
          Colors.black.withValues(alpha: 0.55),
        ],
        stops: const [0.0, 0.36, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _RimPainter oldDelegate) {
    return oldDelegate.accent != accent;
  }
}

/// Diagonal specular band that sweeps from left to right.
class _ShinePainter extends CustomPainter {
  final double progress;
  final Color accent;

  _ShinePainter({required this.progress, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double band = w * 0.30;
    final double travel = w + h * 0.8 + band;
    final double cx = -h * 0.4 - band * 0.5 + travel * progress;
    final Color glow = Color.lerp(Colors.white, accent, 0.28)!;

    canvas.save();
    canvas.translate(cx, h / 2);
    canvas.rotate(-0.42);
    final Rect bandRect = Rect.fromCenter(
      center: Offset.zero,
      width: band,
      height: h * 2.4,
    );
    final Paint paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          glow.withValues(alpha: 0.0),
          glow.withValues(alpha: 0.16),
          glow.withValues(alpha: 0.34),
          glow.withValues(alpha: 0.14),
          glow.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.28, 0.5, 0.72, 1.0],
      ).createShader(bandRect);
    canvas.drawRect(bandRect, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ShinePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.accent != accent;
  }
}
