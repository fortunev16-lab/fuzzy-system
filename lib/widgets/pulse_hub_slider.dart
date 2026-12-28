import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import 'tactile.dart';

/// Signature drag-to-join / drag-to-leave wave control.
/// Spring-snaps on release, glows in join/leave colors and supports tap.
class PulseHubSlider extends StatefulWidget {
  final bool isActive;
  final bool isInitializing;
  final Function(bool) onToggle;

  const PulseHubSlider({
    super.key,
    required this.isActive,
    required this.onToggle,
    this.isInitializing = false,
  });

  @override
  State<PulseHubSlider> createState() => _PulseHubSliderState();
}

class _PulseHubSliderState extends State<PulseHubSlider> {
  static const double _trackHeight = 62;
  static const double _thumbSize = 62;

  double _position = 0.0;
  double _maxScroll = 0.0;
  bool _isDragging = false;
  bool _isPressing = false;

  void _commit(bool enable) {
    HapticFeedback.mediumImpact();
    widget.onToggle(enable);
  }

  void _onDragEnd() {
    setState(() => _isDragging = false);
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

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);
    final Duration snapDuration = reduce ? Duration.zero : AppMotion.medium;
    final Curve snapCurve = reduce ? Curves.linear : Curves.easeOutBack;
    final bool active = widget.isActive;
    final Color accent = active ? AppColors.danger : AppColors.cyanAccent;

    return LayoutBuilder(
      builder: (context, constraints) {
        _maxScroll = math.max(0.0, constraints.maxWidth - _thumbSize);
        if (!_isDragging) {
          _position = active ? _maxScroll : 0.0;
        }

        final Duration trackDuration = _isDragging || reduce
            ? Duration.zero
            : snapDuration;
        final double fillWidth = (_position + _thumbSize).clamp(
          _thumbSize,
          constraints.maxWidth,
        );

        return Semantics(
          label: active
              ? 'Connected to the wave. Slide or tap to leave.'
              : 'Not connected. Slide or tap to join the wave.',
          enabled: !widget.isInitializing,
          child: Opacity(
            opacity: widget.isInitializing ? 0.72 : 1.0,
            child: Container(
              width: double.infinity,
              height: _trackHeight,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_trackHeight / 2),
                color: AppColors.navySurface.withValues(alpha: 0.82),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.09),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: active ? 0.18 : 0.08),
                    blurRadius: 24,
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
                        decoration: BoxDecoration(gradient: AppDepth.topSheen),
                      ),
                    ),

                    // Glowing progress track.
                    AnimatedContainer(
                      duration: trackDuration,
                      curve: snapCurve,
                      width: fillWidth,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(_trackHeight / 2),
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: active
                              ? [
                                  AppColors.danger.withValues(alpha: 0.42),
                                  AppColors.danger.withValues(alpha: 0.92),
                                ]
                              : [
                                  AppColors.cyanAccent.withValues(alpha: 0.28),
                                  AppColors.cyanAccent.withValues(alpha: 0.78),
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
                            widget.isInitializing
                                ? "UNITING ON THE WAVE..."
                                : (active
                                      ? "SLIDE TO LEAVE COMMUNITY"
                                      : "SLIDE TO JOIN COMMUNITY"),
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

                    // Draggable glass thumb.
                    AnimatedPositioned(
                      duration: trackDuration,
                      curve: snapCurve,
                      left: _position,
                      top: 0,
                      child: AnimatedScale(
                        scale: _isDragging ? 1.04 : 1.0,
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
                                : (_) => setState(() => _isPressing = false),
                            onTapCancel: widget.isInitializing
                                ? null
                                : () => setState(() => _isPressing = false),
                            onTap: widget.isInitializing
                                ? null
                                : () => _commit(!active),
                            onHorizontalDragStart: (_) {
                              if (widget.isInitializing) return;
                              HapticFeedback.selectionClick();
                              setState(() {
                                _isDragging = true;
                                _isPressing = false;
                              });
                            },
                            onHorizontalDragUpdate: (details) {
                              if (widget.isInitializing) return;
                              setState(() {
                                _isDragging = true;
                                _position += details.delta.dx;
                                if (_position < 0) _position = 0;
                                if (_position > _maxScroll) {
                                  _position = _maxScroll;
                                }
                              });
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
                                      colors: [Colors.white, Color(0xFFDCE6F2)],
                                    ),
                                    border: Border.all(
                                      color: accent.withValues(alpha: 0.35),
                                      width: 1,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: accent.withValues(alpha: 0.35),
                                        blurRadius: 14,
                                        offset: const Offset(0, 4),
                                      ),
                                      const BoxShadow(
                                        color: Color(0x40000000),
                                        blurRadius: 8,
                                        offset: Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Center(
                                    child: widget.isInitializing
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.4,
                                              color: AppColors.cyanDeep,
                                            ),
                                          )
                                        : Icon(
                                            active
                                                ? Icons
                                                      .power_settings_new_rounded
                                                : Icons.arrow_forward_rounded,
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
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
