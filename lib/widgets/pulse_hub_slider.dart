import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/app_haptics.dart';
import 'tactile.dart';

/// Signature drag-to-join / drag-to-leave wave control.
/// Spring-snaps on release, glows in join/leave colors and supports tap.
class PulseHubSlider extends StatefulWidget {
  final bool isActive;
  final bool isInitializing;
  final bool isRevving;
  final Function(bool) onToggle;

  const PulseHubSlider({
    super.key,
    required this.isActive,
    required this.onToggle,
    this.isInitializing = false,
    this.isRevving = false,
  });

  @override
  State<PulseHubSlider> createState() => _PulseHubSliderState();
}

class _PulseHubSliderState extends State<PulseHubSlider>
    with SingleTickerProviderStateMixin {
  static const double _trackHeight = 62;
  static const double _thumbSize = 62;

  double _position = 0.0;
  double _maxScroll = 0.0;
  bool _isDragging = false;
  bool _isPressing = false;
  bool _thresholdArmed = false;

  late final AnimationController _revController;
  double _lastRevT = 0.0;
  bool _halfBeatFired = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _revController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    )..addListener(_onRevTick);
    if (widget.isRevving) _startRev();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool reduce = AppMotion.reduceMotion(context);
    if (reduce == _reduceMotion) return;
    _reduceMotion = reduce;
    if (!widget.isRevving) return;
    if (reduce) {
      _revController.stop();
    } else {
      _startRev();
    }
  }

  /// Engine beat: one strong pulse per cycle and a lighter one at mid-cycle.
  void _onRevTick() {
    if (!widget.isRevving || _reduceMotion || !mounted) return;
    final double t = _revController.value;
    if (t < _lastRevT) {
      _halfBeatFired = false;
      AppHaptics.enginePulse(1.0);
    } else if (!_halfBeatFired && t >= 0.52) {
      _halfBeatFired = true;
      AppHaptics.enginePulse(0.42);
    }
    _lastRevT = t;
  }

  /// Starts the rev. Reduce motion keeps the single starting pulse only.
  void _startRev() {
    _lastRevT = 0.0;
    _halfBeatFired = false;
    if (!_reduceMotion) _revController.repeat();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.isRevving) return;
      AppHaptics.enginePulse(0.85);
    });
  }

  void _stopRev() {
    _revController.stop();
    _revController.value = 0.0;
    _lastRevT = 0.0;
    _halfBeatFired = false;
  }

  @override
  void didUpdateWidget(PulseHubSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRevving != oldWidget.isRevving) {
      if (widget.isRevving) {
        _startRev();
      } else {
        _stopRev();
      }
    }
  }

  @override
  void dispose() {
    _revController.dispose();
    super.dispose();
  }

  void _commit(bool enable) {
    AppHaptics.commit();
    widget.onToggle(enable);
  }

  void _onDragEnd() {
    setState(() {
      _isDragging = false;
      _thresholdArmed = false;
    });
    if (widget.isInitializing) return;

    if (widget.isActive) {
      if (_position < _maxScroll * 0.4) {
        _commit(false);
      } else {
        setState(() => _position = _maxScroll);
      }
    } else {
      if (_position > _maxScroll * 0.6) {
        _commit(true);
      } else {
        setState(() => _position = 0);
      }
    }
  }

  /// Returns true when the drag has just crossed the commit threshold.
  bool _checkThreshold() {
    final bool armed = widget.isActive
        ? _position <= _maxScroll * 0.4
        : _position >= _maxScroll * 0.6;
    if (armed == _thresholdArmed) return false;
    _thresholdArmed = armed;
    return armed;
  }

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);
    final Duration snapDuration = reduce ? Duration.zero : AppMotion.medium;
    final Curve snapCurve = reduce ? Curves.linear : Curves.easeOutBack;
    final bool active = widget.isActive;
    final Color accent = active ? AppColors.danger : AppColors.cyanAccent;
    final bool revving = widget.isRevving && !reduce;

    return AnimatedBuilder(
      animation: _revController,
      builder: (context, child) {
        return LayoutBuilder(
          builder: (context, constraints) {
            _maxScroll = math.max(0.0, constraints.maxWidth - _thumbSize);
            if (!_isDragging) {
              _position = (active || widget.isRevving) ? _maxScroll : 0.0;
            }

            // Engine simulation: two jitter harmonics, a slow tension sway
            // and a pulsing heat glow that runs off the revving clock.
            final double revT = _revController.value;
            final double heat = revving
                ? (0.5 + 0.5 * math.sin(revT * math.pi * 2))
                : 0.0;
            double revOffset = 0.0;
            double revScale = 1.0;
            if (revving) {
              final double microJitter =
                  math.sin(revT * math.pi * 12) * 1.1 +
                  math.sin(revT * math.pi * 7 + 1.1) * 0.7;
              final double tensionPulse = math.sin(revT * math.pi * 2) * 2.2;
              revOffset = microJitter * 0.8 + tensionPulse;
              revScale = 1.0 + 0.03 * heat;
            }

            final double effectivePos =
                (_position + revOffset).clamp(0.0, _maxScroll);

            final Duration trackDuration =
                (_isDragging || widget.isRevving || reduce)
                    ? Duration.zero
                    : snapDuration;
            final double fillWidth = (effectivePos + _thumbSize).clamp(
              _thumbSize,
              constraints.maxWidth,
            );

            final String labelText = widget.isRevving
                ? "CONFIRM TERMS TO JOIN..."
                : (active
                      ? "SLIDE TO LEAVE COMMUNITY"
                      : "SLIDE TO JOIN COMMUNITY");

            return Semantics(
              label: active
                  ? 'Connected to the wave. Slide or tap to leave.'
                  : 'Not connected. Slide or tap to join the wave.',
              enabled: !widget.isInitializing,
              child: Container(
                  width: double.infinity,
                  height: _trackHeight,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(_trackHeight / 2),
                    color: AppColors.navySurface.withValues(alpha: 0.82),
                    border: Border.all(
                      color: revving
                          ? AppColors.cyanAccent.withValues(
                              alpha: 0.35 + 0.30 * heat,
                            )
                          : Colors.white.withValues(alpha: 0.09),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(
                          alpha: revving
                              ? 0.24 + 0.20 * heat
                              : (active ? 0.18 : 0.08),
                        ),
                        blurRadius: revving ? 26 + 8 * heat : 24,
                        spreadRadius: -6,
                        offset: const Offset(0, 8),
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.36),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(_trackHeight / 2),
                    child: Stack(
                      children: [
                        const Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: AppDepth.topSheen,
                            ),
                          ),
                        ),

                        // Glowing progress track.
                        AnimatedContainer(
                          duration: trackDuration,
                          curve: snapCurve,
                          width: fillWidth,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(
                              _trackHeight / 2,
                            ),
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: active
                                  ? [
                                      AppColors.danger.withValues(alpha: 0.42),
                                      AppColors.danger.withValues(
                                        alpha: revving
                                            ? 0.92 + 0.06 * heat
                                            : 0.92,
                                      ),
                                    ]
                                  : [
                                      AppColors.cyanAccent.withValues(
                                        alpha: 0.28,
                                      ),
                                      AppColors.cyanAccent.withValues(
                                        alpha: revving
                                            ? 0.78 + 0.16 * heat
                                            : 0.78,
                                      ),
                                    ],
                            ),
                          ),
                        ),

                        // Label with a soft shadow for contrast.
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 70),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                labelText,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.92),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  letterSpacing: 1.0,
                                  shadows: const [
                                    Shadow(
                                      color: Color(0x80000000),
                                      blurRadius: 8,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Speed lines and sparks while the engine revs.
                        if (revving)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _RevFxPainter(
                                  t: revT,
                                  thumbX: effectivePos + _thumbSize / 2,
                                  color: AppColors.cyanAccent,
                                ),
                              ),
                            ),
                          ),

                        // Draggable glass thumb.
                        AnimatedPositioned(
                          duration: trackDuration,
                          curve: snapCurve,
                          left: effectivePos,
                          top: 0,
                          child: AnimatedScale(
                            scale: (_isDragging ? 1.04 : 1.0) * revScale,
                            duration: reduce ? Duration.zero : AppMotion.fast,
                            curve: AppMotion.easeOut,
                            child: TactileScale(
                              pressed: _isPressing,
                              enabled: !_isDragging && !widget.isInitializing,
                              spec: TactileSpec.soft,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapDown: widget.isInitializing
                                    ? null
                                    : (_) => setState(() => _isPressing = true),
                                onTapUp: widget.isInitializing
                                    ? null
                                    : (_) =>
                                          setState(() => _isPressing = false),
                                onTapCancel: widget.isInitializing
                                    ? null
                                    : () =>
                                          setState(() => _isPressing = false),
                                onTap: widget.isInitializing
                                    ? null
                                    : () => _commit(!active),
                                onHorizontalDragStart: (_) {
                                  if (widget.isInitializing) return;
                                  AppHaptics.tick();
                                  setState(() {
                                    _isDragging = true;
                                    _isPressing = false;
                                    _thresholdArmed = false;
                                  });
                                },
                                onHorizontalDragUpdate: (details) {
                                  if (widget.isInitializing) return;
                                  bool armedNow = false;
                                  setState(() {
                                    _isDragging = true;
                                    _position += details.delta.dx;
                                    if (_position < 0) _position = 0;
                                    if (_position > _maxScroll) {
                                      _position = _maxScroll;
                                    }
                                    armedNow = _checkThreshold();
                                  });
                                  if (armedNow) AppHaptics.enginePulse(0.6);
                                },
                                onHorizontalDragEnd: (_) => _onDragEnd(),
                                onHorizontalDragCancel: _onDragEnd,
                                child: SizedBox(
                                  width: _thumbSize,
                                  height: _thumbSize,
                                  child: Padding(
                                    padding: const EdgeInsets.all(5),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: const LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            Colors.white,
                                            Color(0xFFDCE6F2),
                                          ],
                                        ),
                                        border: Border.all(
                                          color: accent.withValues(alpha: 0.35),
                                          width: 1,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: accent.withValues(
                                              alpha: 0.35,
                                            ),
                                            blurRadius: 14,
                                            offset: const Offset(0, 4),
                                          ),
                                          if (revving)
                                            BoxShadow(
                                              color: AppColors.cyanAccent
                                                  .withValues(
                                                    alpha: 0.30 + 0.35 * heat,
                                                  ),
                                              blurRadius: 22 + 12 * heat,
                                              spreadRadius: 1,
                                            ),
                                          const BoxShadow(
                                            color: Color(0x40000000),
                                            blurRadius: 8,
                                            offset: Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                      child: Center(
                                        child: Transform.rotate(
                                                angle: revving
                                                    ? math.sin(
                                                            revT *
                                                                math.pi *
                                                                8,
                                                          ) *
                                                          0.06
                                                    : 0.0,
                                                child: Icon(
                                                  active
                                                      ? Icons
                                                            .power_settings_new_rounded
                                                      : Icons
                                                            .arrow_forward_rounded,
                                                  color: active
                                                      ? AppColors.danger
                                                      : AppColors.cyanDeep,
                                                  size: 26,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            );
          },
        );
      },
    );
  }
}

/// One spark seed. The painter turns it into a looping ember trail.
class _Spark {
  final double phase;
  final double speed;
  final double driftX;
  final double spawnY;
  final double wobble;
  final double gravity;
  final double size;
  final double streak;

  const _Spark({
    required this.phase,
    required this.speed,
    required this.driftX,
    required this.spawnY,
    required this.wobble,
    required this.gravity,
    required this.size,
    required this.streak,
  });
}

/// Paints speed lines and sparks that leave the back of the thumb.
class _RevFxPainter extends CustomPainter {
  final double t;
  final double thumbX;
  final Color color;

  _RevFxPainter({required this.t, required this.thumbX, required this.color});

  static final List<_Spark> _sparks = _buildSparks();

  static List<_Spark> _buildSparks() {
    final math.Random rng = math.Random(7);
    return List<_Spark>.generate(18, (int i) {
      return _Spark(
        phase: rng.nextDouble(),
        speed: 0.85 + rng.nextDouble() * 0.9,
        driftX: 26 + rng.nextDouble() * 52,
        spawnY: (rng.nextDouble() - 0.5) * 28,
        wobble: rng.nextDouble() * math.pi * 2,
        gravity: -16 + rng.nextDouble() * 34,
        size: 1.1 + rng.nextDouble() * 1.9,
        streak: 4 + rng.nextDouble() * 9,
      );
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double cy = size.height / 2;
    final Paint stroke = Paint()
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final Paint fill = Paint()..style = PaintingStyle.fill;

    // Air streaks that slide left through the track.
    for (int i = 0; i < 5; i++) {
      final double p = (t * 1.5 + i * 0.21) % 1.0;
      final double x = size.width * (1.0 - p * 0.9);
      final double len = 16 + (i % 3) * 11;
      final double y = cy + (i - 2) * 13.0;
      stroke
        ..strokeWidth = 1.3
        ..color = Colors.white.withValues(alpha: 0.03 + 0.15 * (1 - p));
      canvas.drawLine(Offset(x, y), Offset(x + len, y), stroke);
    }

    // Slow ember bloom at the back edge of the thumb.
    final double pulse = 0.5 + 0.5 * math.sin(t * math.pi * 2);
    fill.color = color.withValues(alpha: 0.09 + 0.09 * pulse);
    canvas.drawCircle(Offset(thumbX - 14, cy), 14 + pulse * 9, fill);

    // Sparks fly left from the thumb, curve down and burn out.
    for (final _Spark s in _sparks) {
      final double p = (t + s.phase) % 1.0;
      final double fade = math.pow(1 - p, 1.4).toDouble();
      final double x = thumbX - 14 - s.driftX * s.speed * p;
      final double y =
          cy +
          s.spawnY * (0.35 + p * 0.55) +
          s.gravity * p * p +
          math.sin(s.wobble + p * 7) * 3 * p;
      final double r = s.size * (1 - p * 0.55);
      final Color core = Color.lerp(Colors.white, color, p)!;

      fill.color = color.withValues(alpha: 0.16 * fade);
      canvas.drawCircle(Offset(x, y), r * 2.6, fill);
      fill.color = core.withValues(alpha: 0.92 * fade);
      canvas.drawCircle(Offset(x, y), r, fill);

      stroke
        ..strokeWidth = r * 1.1
        ..color = core.withValues(alpha: 0.42 * fade);
      canvas.drawLine(
        Offset(x, y),
        Offset(x + s.streak * (1.3 - p), y + s.gravity * 0.02),
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_RevFxPainter oldDelegate) {
    return oldDelegate.t != t ||
        oldDelegate.thumbX != thumbX ||
        oldDelegate.color != color;
  }
}
