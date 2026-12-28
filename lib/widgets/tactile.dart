import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Strength of the tactile press response.
///
/// All weights share one spring release, so the motion feels related across
/// the application. Only the depth of the press and the shadow fade differ.
enum TactileWeight {
  /// Navigation slots, list rows, small text actions. Very restrained.
  subtle,

  /// Chips, filter pills, icon buttons, small action tiles.
  soft,

  /// Primary and secondary buttons, interactive cards.
  firm,

  /// Floating or signature call-to-action buttons.
  hero,
}

/// Haptic that is fired when the element activates.
enum TactileHaptic { none, selection, light, medium }

/// Motion and depth parameters for one press interaction.
@immutable
class TactileSpec {
  /// Horizontal scale at full press. Values above 1.0 give a tiny cushion-like
  /// sideways expansion while the element compresses vertically.
  final double pressScaleX;

  /// Vertical scale at full press. Values below 1.0 compress the element.
  final double pressScaleY;

  /// Time to reach the pressed state after touch down. Kept short so the
  /// element answers the finger immediately.
  final Duration pressDuration;

  /// Spring that returns the element to rest after release.
  final double springStiffness;
  final double springDamping;

  /// Shadow opacity multiplier at full press (1.0 = no change).
  final double shadowOpacity;

  /// Haptic used by default for this weight.
  final TactileHaptic haptic;

  const TactileSpec({
    required this.pressScaleX,
    required this.pressScaleY,
    this.pressDuration = const Duration(milliseconds: 95),
    required this.springStiffness,
    required this.springDamping,
    this.shadowOpacity = 0.55,
    required this.haptic,
  });

  static const TactileSpec subtle = TactileSpec(
    pressScaleX: 1.0,
    pressScaleY: 0.982,
    springStiffness: 560,
    springDamping: 36,
    shadowOpacity: 0.80,
    haptic: TactileHaptic.selection,
  );

  static const TactileSpec soft = TactileSpec(
    pressScaleX: 1.005,
    pressScaleY: 0.966,
    springStiffness: 480,
    springDamping: 31,
    shadowOpacity: 0.65,
    haptic: TactileHaptic.selection,
  );

  static const TactileSpec firm = TactileSpec(
    pressScaleX: 1.007,
    pressScaleY: 0.955,
    springStiffness: 430,
    springDamping: 29,
    shadowOpacity: 0.55,
    haptic: TactileHaptic.light,
  );

  static const TactileSpec hero = TactileSpec(
    pressScaleX: 1.010,
    pressScaleY: 0.940,
    springStiffness: 380,
    springDamping: 27,
    shadowOpacity: 0.45,
    haptic: TactileHaptic.light,
  );

  /// Interactive cards: a soft vertical cushion with a whisper of sideways
  /// give.
  static const TactileSpec card = TactileSpec(
    pressScaleX: 1.006,
    pressScaleY: 0.964,
    springStiffness: 450,
    springDamping: 30,
    shadowOpacity: 0.55,
    haptic: TactileHaptic.selection,
  );

  /// Circular icon buttons: compress a little more evenly.
  static const TactileSpec icon = TactileSpec(
    pressScaleX: 1.010,
    pressScaleY: 0.930,
    springStiffness: 440,
    springDamping: 29,
    shadowOpacity: 0.55,
    haptic: TactileHaptic.light,
  );

  /// Builds a squish spec from a single legacy scale value (for example 0.97).
  factory TactileSpec.fromScale(
    double scale, {
    TactileSpec base = TactileSpec.soft,
  }) {
    final double s = scale.clamp(0.80, 1.0);
    if (s >= 0.999) return base;
    final double depth = 1.0 - s;
    return base.copyWith(pressScaleY: s, pressScaleX: 1.0 + depth * 0.22);
  }

  static TactileSpec of(TactileWeight weight) {
    switch (weight) {
      case TactileWeight.subtle:
        return subtle;
      case TactileWeight.soft:
        return soft;
      case TactileWeight.firm:
        return firm;
      case TactileWeight.hero:
        return hero;
    }
  }

  TactileSpec copyWith({
    double? pressScaleX,
    double? pressScaleY,
    Duration? pressDuration,
    double? springStiffness,
    double? springDamping,
    double? shadowOpacity,
    TactileHaptic? haptic,
  }) {
    return TactileSpec(
      pressScaleX: pressScaleX ?? this.pressScaleX,
      pressScaleY: pressScaleY ?? this.pressScaleY,
      pressDuration: pressDuration ?? this.pressDuration,
      springStiffness: springStiffness ?? this.springStiffness,
      springDamping: springDamping ?? this.springDamping,
      shadowOpacity: shadowOpacity ?? this.shadowOpacity,
      haptic: haptic ?? this.haptic,
    );
  }
}

void _fireHaptic(TactileHaptic haptic) {
  switch (haptic) {
    case TactileHaptic.none:
      break;
    case TactileHaptic.selection:
      HapticFeedback.selectionClick();
      break;
    case TactileHaptic.light:
      HapticFeedback.lightImpact();
      break;
    case TactileHaptic.medium:
      HapticFeedback.mediumImpact();
      break;
  }
}

/// Drives press progress (0 at rest, 1 at full press) with a fast press-in
/// and a lightly damped spring release that adds a subtle rebound.
class _PressSpring {
  _PressSpring(
    TickerProvider vsync, {
    required this.pressDuration,
    required this.stiffness,
    required this.damping,
  }) : controller = AnimationController.unbounded(vsync: vsync);

  final AnimationController controller;
  final Duration pressDuration;
  final double stiffness;
  final double damping;

  void press() {
    controller.animateTo(
      1.0,
      duration: pressDuration,
      curve: Curves.easeOutCubic,
    );
  }

  void release() {
    if (controller.value <= 0.001 && controller.velocity <= 0.0) {
      controller.value = 0.0;
      return;
    }
    final SpringDescription spring = SpringDescription(
      mass: 1.0,
      stiffness: stiffness,
      damping: damping,
    );
    controller.animateWith(
      SpringSimulation(
        spring,
        controller.value,
        0.0,
        controller.velocity,
        snapToEnd: true,
      ),
    );
  }

  void cancel() {
    controller.stop();
    controller.value = 0.0;
  }

  void dispose() => controller.dispose();
}

/// Reusable tactile press region.
///
/// On touch down the child compresses with [spec] and shadows can fade using
/// the `press` value passed to [builder] (0 = rest, 1 = full press). On
/// release it springs back with a small rebound. Honours the system
/// reduced-motion setting: when enabled, no transform is applied.
class TactilePressable extends StatefulWidget {
  final Widget? child;

  /// Optional builder that receives the animated press progress (0..1) so
  /// surfaces can lower their shadows while pressed.
  final Widget Function(BuildContext context, double press)? builder;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool enabled;
  final TactileSpec spec;

  /// Set false to silence the default haptic.
  final bool haptic;
  final TactileHaptic? hapticType;

  final String? semanticLabel;
  final bool? selected;
  final bool button;
  final bool excludeSemantics;

  /// Set false when an ancestor already provides the semantics wrapper.
  final bool provideSemantics;

  final HitTestBehavior behavior;

  const TactilePressable({
    super.key,
    this.child,
    this.builder,
    this.onTap,
    this.onLongPress,
    this.enabled = true,
    this.spec = TactileSpec.soft,
    this.haptic = true,
    this.hapticType,
    this.semanticLabel,
    this.selected,
    this.button = true,
    this.excludeSemantics = false,
    this.provideSemantics = true,
    this.behavior = HitTestBehavior.opaque,
  }) : assert(child != null || builder != null);

  @override
  State<TactilePressable> createState() => _TactilePressableState();
}

class _TactilePressableState extends State<TactilePressable>
    with SingleTickerProviderStateMixin {
  late final _PressSpring _spring;

  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _spring = _PressSpring(
      this,
      pressDuration: widget.spec.pressDuration,
      stiffness: widget.spec.springStiffness,
      damping: widget.spec.springDamping,
    );
  }

  bool get _interactive => widget.enabled && widget.onTap != null;

  @override
  void didUpdateWidget(covariant TactilePressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_interactive && _pressed) {
      _pressed = false;
      _spring.cancel();
    }
  }

  @override
  void dispose() {
    _spring.dispose();
    super.dispose();
  }

  void _setPressed(bool value) {
    if (!_interactive || _pressed == value || !mounted) return;
    _pressed = value;
    if (AppMotion.reduceMotion(context)) return;
    if (value) {
      _spring.press();
    } else {
      _spring.release();
    }
  }

  void _handleTap() {
    if (!_interactive) return;
    final TactileHaptic haptic = widget.haptic
        ? (widget.hapticType ?? widget.spec.haptic)
        : TactileHaptic.none;
    _fireHaptic(haptic);
    widget.onTap!.call();
  }

  void _handleLongPress() {
    if (!_interactive) return;
    final TactileHaptic haptic = widget.haptic
        ? (widget.hapticType ?? widget.spec.haptic)
        : TactileHaptic.none;
    _fireHaptic(haptic);
    widget.onLongPress?.call();
  }

  Widget _buildContent(BuildContext context, bool reduce) {
    return AnimatedBuilder(
      animation: _spring.controller,
      child: widget.builder == null ? widget.child : null,
      builder: (BuildContext context, Widget? cachedChild) {
        final double raw = reduce
            ? (_pressed ? 1.0 : 0.0)
            : _spring.controller.value;
        final double progress = raw.clamp(0.0, 1.0);
        final double sx = 1.0 + (widget.spec.pressScaleX - 1.0) * raw;
        final double sy = 1.0 + (widget.spec.pressScaleY - 1.0) * raw;

        final Widget content = widget.builder != null
            ? widget.builder!(context, progress)
            : cachedChild!;

        if (reduce) return content;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(sx, sy, 1.0),
          child: content,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);
    Widget content = _buildContent(context, reduce);

    if (!_interactive) {
      if (widget.provideSemantics && widget.semanticLabel != null) {
        content = Semantics(
          button: widget.button,
          enabled: false,
          selected: widget.selected,
          label: widget.semanticLabel,
          excludeSemantics: widget.excludeSemantics,
          child: content,
        );
      }
      return content;
    }

    // Listener answers at the first pointer-down event, so the press starts
    // immediately even inside a scroll view where tap recognizers wait.
    final Widget gesture = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Listener(
        behavior: widget.behavior,
        onPointerDown: (_) => _setPressed(true),
        onPointerUp: (_) => _setPressed(false),
        onPointerCancel: (_) => _setPressed(false),
        child: GestureDetector(
          behavior: widget.behavior,
          excludeFromSemantics: widget.provideSemantics,
          onTap: _handleTap,
          onLongPress: widget.onLongPress == null ? null : _handleLongPress,
          child: content,
        ),
      ),
    );

    if (widget.provideSemantics) {
      content = Semantics(
        button: widget.button,
        enabled: widget.enabled,
        selected: widget.selected,
        label: widget.semanticLabel,
        excludeSemantics: widget.excludeSemantics,
        onTap: _handleTap,
        onLongPress: widget.onLongPress == null ? null : _handleLongPress,
        child: gesture,
      );
    } else {
      content = gesture;
    }
    return content;
  }
}

/// Spring-driven press scale driven by an external pressed flag.
/// Used by custom gesture controls such as the wave slider thumb.
class TactileScale extends StatefulWidget {
  final bool pressed;
  final TactileSpec spec;
  final Widget child;
  final bool enabled;

  const TactileScale({
    super.key,
    required this.pressed,
    required this.child,
    this.spec = TactileSpec.soft,
    this.enabled = true,
  });

  @override
  State<TactileScale> createState() => _TactileScaleState();
}

class _TactileScaleState extends State<TactileScale>
    with SingleTickerProviderStateMixin {
  late final _PressSpring _spring;

  @override
  void initState() {
    super.initState();
    _spring = _PressSpring(
      this,
      pressDuration: widget.spec.pressDuration,
      stiffness: widget.spec.springStiffness,
      damping: widget.spec.springDamping,
    );
  }

  @override
  void didUpdateWidget(covariant TactileScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pressed == widget.pressed) return;
    if (widget.pressed && widget.enabled) {
      if (!AppMotion.reduceMotion(context)) _spring.press();
    } else {
      if (!AppMotion.reduceMotion(context)) {
        _spring.release();
      } else {
        _spring.cancel();
      }
    }
  }

  @override
  void dispose() {
    _spring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);
    if (reduce) return widget.child;
    final bool pressed = widget.pressed && widget.enabled;
    return AnimatedBuilder(
      animation: _spring.controller,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        final double raw = pressed && _spring.controller.value == 0
            ? 1.0
            : _spring.controller.value;
        final double sx = 1.0 + (widget.spec.pressScaleX - 1.0) * raw;
        final double sy = 1.0 + (widget.spec.pressScaleY - 1.0) * raw;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(sx, sy, 1.0),
          child: child,
        );
      },
    );
  }
}

/// Little pop animation for like, favourite and selected icons.
///
/// On activation the child scales up briefly and springs back with a soft
/// settle. On deactivation it gives a small dip. No movement happens when
/// reduce motion is on.
class TactilePop extends StatefulWidget {
  final bool active;
  final Widget child;
  final double peak;
  final double dip;
  final TactileHaptic haptic;

  const TactilePop({
    super.key,
    required this.active,
    required this.child,
    this.peak = 1.26,
    this.dip = 0.92,
    this.haptic = TactileHaptic.none,
  });

  @override
  State<TactilePop> createState() => _TactilePopState();
}

class _TactilePopState extends State<TactilePop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  Animation<double> _scale = const AlwaysStoppedAnimation<double>(1.0);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
  }

  @override
  void didUpdateWidget(covariant TactilePop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active) return;
    if (widget.haptic != TactileHaptic.none) {
      _fireHaptic(widget.haptic);
    }
    if (AppMotion.reduceMotion(context)) return;
    if (widget.active) {
      _scale = TweenSequence<double>([
        TweenSequenceItem(
          tween: Tween<double>(
            begin: 1.0,
            end: widget.peak,
          ).chain(CurveTween(curve: Curves.easeOutCubic)),
          weight: 38,
        ),
        TweenSequenceItem(
          tween: Tween<double>(
            begin: widget.peak,
            end: 1.0,
          ).chain(CurveTween(curve: Curves.easeOutBack)),
          weight: 62,
        ),
      ]).animate(_controller);
    } else {
      _scale = TweenSequence<double>([
        TweenSequenceItem(
          tween: Tween<double>(
            begin: 1.0,
            end: widget.dip,
          ).chain(CurveTween(curve: Curves.easeOutCubic)),
          weight: 35,
        ),
        TweenSequenceItem(
          tween: Tween<double>(
            begin: widget.dip,
            end: 1.0,
          ).chain(CurveTween(curve: Curves.easeOutCubic)),
          weight: 65,
        ),
      ]).animate(_controller);
    }
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduceMotion(context)) return widget.child;
    return AnimatedBuilder(
      animation: _scale,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        return Transform.scale(scale: _scale.value, child: child);
      },
    );
  }
}
