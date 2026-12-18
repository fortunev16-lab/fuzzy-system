import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Shared press micro-interaction: subtle scale, haptic tick and semantics.
/// Used by cards, mosaic boxes and custom buttons.
class SquadPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool enabled;
  final double pressedScale;
  final bool haptic;
  final String? semanticLabel;
  final HitTestBehavior behavior;

  const SquadPressable({
    super.key,
    required this.child,
    this.onTap,
    this.enabled = true,
    this.pressedScale = 0.97,
    this.haptic = true,
    this.semanticLabel,
    this.behavior = HitTestBehavior.opaque,
  });

  @override
  State<SquadPressable> createState() => _SquadPressableState();
}

class _SquadPressableState extends State<SquadPressable> {
  bool _pressed = false;

  bool get _interactive => widget.enabled && widget.onTap != null;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  void _handleTap() {
    if (!_interactive) return;
    if (widget.haptic) {
      HapticFeedback.selectionClick();
    }
    widget.onTap!.call();
  }

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);
    final double scale =
        (_pressed && _interactive && !reduce) ? widget.pressedScale : 1.0;

    return Semantics(
      button: widget.onTap != null,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      child: MouseRegion(
        cursor: _interactive ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: widget.behavior,
          onTapDown: _interactive ? (_) => _setPressed(true) : null,
          onTapUp: _interactive ? (_) => _setPressed(false) : null,
          onTapCancel: _interactive ? () => _setPressed(false) : null,
          onTap: _interactive ? _handleTap : null,
          child: AnimatedScale(
            scale: scale,
            duration: reduce ? Duration.zero : AppMotion.fast,
            curve: AppMotion.easeOut,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
