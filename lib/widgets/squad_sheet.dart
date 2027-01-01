import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Shared glass backdrop for every window that does not fill the screen.
///
/// The blur and the dark scrim grow from clear to full as the window opens,
/// and fade back out as it closes. Reduce motion skips the fade.
class SquadGlassBackdrop extends StatelessWidget {
  final Animation<double> animation;
  final bool reduce;
  final bool glass;
  final VoidCallback? onDismiss;
  final String dismissLabel;

  const SquadGlassBackdrop({
    super.key,
    required this.animation,
    required this.reduce,
    this.glass = true,
    this.onDismiss,
    this.dismissLabel = 'Close window',
  });

  static const double blurSigma = 20;
  static const double scrimOpacity = 0.58;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (BuildContext context, Widget? child) {
        final double t = reduce ? 1.0 : animation.value.clamp(0.0, 1.0);
        return Stack(
          fit: StackFit.expand,
          children: [
            // Some windows (the consent sheet) skip the veil so the live
            // screen behind them stays clear and bright.
            if (glass)
              BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: blurSigma * t,
                  sigmaY: blurSigma * t,
                ),
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: scrimOpacity * t),
                ),
              ),
            if (onDismiss != null)
              Semantics(
                button: true,
                label: dismissLabel,
                onTap: onDismiss,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onDismiss,
                  child: const SizedBox.expand(),
                ),
              ),
          ],
        );
      },
    );
  }
}

enum SquadGlassStyle { dialog, sheet }

/// Full-screen page that lays out a dialog or a bottom sheet over the animated
/// glass backdrop and animates the window in and out.
class _SquadGlassPage extends StatefulWidget {
  final Animation<double> animation;
  final SquadGlassStyle style;
  final bool reduce;
  final bool glass;
  final bool barrierDismissible;
  final Widget child;

  const _SquadGlassPage({
    required this.animation,
    required this.style,
    required this.reduce,
    required this.glass,
    required this.barrierDismissible,
    required this.child,
  });

  @override
  State<_SquadGlassPage> createState() => _SquadGlassPageState();
}

class _SquadGlassPageState extends State<_SquadGlassPage> {
  late final CurvedAnimation _enter;
  late final CurvedAnimation _backdrop;

  /// Downward drag on a sheet, so members can pull it closed.
  double _dragOffset = 0;
  double? _dragStartY;
  bool _dragCancelled = false;
  bool _sheetScrollAtTop = true;

  @override
  void initState() {
    super.initState();
    final bool isSheet = widget.style == SquadGlassStyle.sheet;
    _enter = CurvedAnimation(
      parent: widget.animation,
      curve: isSheet ? AppMotion.emphasizedDecelerate : Curves.easeOutBack,
      reverseCurve: isSheet ? Curves.easeInCubic : AppMotion.emphasizedAccelerate,
    );
    // The backdrop fades a little softer than the window, so the blur does
    // not snap in or out.
    _backdrop = CurvedAnimation(
      parent: widget.animation,
      curve: const Interval(0.0, 0.85, curve: Curves.easeOutCubic),
      reverseCurve: const Interval(0.0, 1.0, curve: Curves.easeInOutCubic),
    );
  }

  @override
  void dispose() {
    _enter.dispose();
    _backdrop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isSheet = widget.style == SquadGlassStyle.sheet;
    final bool reduce = widget.reduce;
    return Stack(
      fit: StackFit.expand,
      children: [
        SquadGlassBackdrop(
          animation: _backdrop,
          reduce: reduce,
          glass: widget.glass,
          onDismiss: widget.barrierDismissible
              ? () => Navigator.of(context).maybePop()
              : null,
        ),
        AnimatedBuilder(
          animation: _enter,
          // Transparent Material gives every sheet the theme text style, so
          // plain Text widgets never fall back to underlined default text.
          child: Material(
            type: MaterialType.transparency,
            child: widget.child,
          ),
          builder: (BuildContext context, Widget? child) {
            if (reduce || child == null) return child ?? const SizedBox.shrink();
            final double raw = _enter.value;
            final double t = raw.clamp(0.0, 1.04);
            final double fade = raw.clamp(0.0, 1.0);
            if (isSheet) {
              return Align(
                alignment: Alignment.bottomCenter,
                child: NotificationListener<ScrollNotification>(
                  onNotification: (ScrollNotification notification) {
                    if (notification.metrics.axis == Axis.vertical) {
                      _sheetScrollAtTop =
                          notification.metrics.pixels <=
                              notification.metrics.minScrollExtent + 2;
                    }
                    return false;
                  },
                  child: Listener(
                    onPointerDown: (PointerDownEvent event) {
                      _dragCancelled = false;
                      _dragStartY = _sheetScrollAtTop
                          ? event.position.dy
                          : null;
                    },
                    onPointerMove: (PointerMoveEvent event) {
                      final double? startY = _dragStartY;
                      if (startY == null || _dragCancelled) return;
                      final double dy = event.position.dy - startY;
                      if (dy < -12) {
                        // Upward motion scrolls the sheet; it does not close it.
                        _dragCancelled = true;
                        if (_dragOffset != 0) {
                          setState(() => _dragOffset = 0);
                        }
                        return;
                      }
                      final double next = dy.clamp(0.0, 260.0);
                      if ((next - _dragOffset).abs() > 0.5) {
                        setState(() => _dragOffset = next);
                      }
                    },
                    onPointerUp: (_) {
                      _dragStartY = null;
                      if (_dragOffset > 90) {
                        Navigator.of(context).maybePop();
                      } else if (_dragOffset != 0) {
                        setState(() => _dragOffset = 0);
                      }
                    },
                    onPointerCancel: (_) {
                      _dragStartY = null;
                      if (_dragOffset != 0) {
                        setState(() => _dragOffset = 0);
                      }
                    },
                    child: SizedBox(
                      width: double.infinity,
                      child: Opacity(
                        opacity: fade,
                        child: Transform.translate(
                          offset: Offset(0, (1 - t) * 46 + _dragOffset),
                          child: Transform.scale(
                            scale: 0.94 + 0.06 * t,
                            alignment: Alignment.bottomCenter,
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }
            return Center(
              child: Opacity(
                opacity: fade,
                child: Transform.translate(
                  offset: Offset(0, (1 - t) * 18),
                  child: Transform.scale(
                    scale: 0.90 + 0.10 * t,
                    child: child,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Opens a dialog over the animated glass blur backdrop.
///
/// Works like [showDialog], but the background blurs in and out smoothly.
Future<T?> showSquadDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  final bool reduce = AppMotion.reduceMotion(context);
  return Navigator.of(context, rootNavigator: useRootNavigator).push<T>(
    PageRouteBuilder<T>(
      opaque: false,
      barrierDismissible: false,
      barrierColor: null,
      barrierLabel: 'Dismiss window',
      allowSnapshotting: false,
      transitionDuration:
          reduce ? Duration.zero : const Duration(milliseconds: 300),
      reverseTransitionDuration:
          reduce ? Duration.zero : const Duration(milliseconds: 220),
      pageBuilder:
          (
            BuildContext pageContext,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
          ) {
            return _SquadGlassPage(
              animation: animation,
              style: SquadGlassStyle.dialog,
              reduce: reduce,
              glass: true,
              barrierDismissible: barrierDismissible,
              child: Builder(builder: builder),
            );
          },
    ),
  );
}

/// Shared modal sheet opener for My Squad.
///
/// Every bottom sheet gets the same animated glass blur backdrop, the same
/// clear background and a short soft rise. Reduce motion turns the animation
/// off. Set [glassBackdrop] to false when the live screen behind the sheet
/// must stay clear (for example the revving join slider).
Future<T?> showSquadSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool glassBackdrop = true,
}) {
  final bool reduce = AppMotion.reduceMotion(context);
  return Navigator.of(context).push<T>(
    PageRouteBuilder<T>(
      opaque: false,
      barrierDismissible: false,
      barrierColor: null,
      barrierLabel: 'Dismiss sheet',
      allowSnapshotting: false,
      transitionDuration:
          reduce ? Duration.zero : const Duration(milliseconds: 320),
      reverseTransitionDuration:
          reduce ? Duration.zero : const Duration(milliseconds: 240),
      pageBuilder:
          (
            BuildContext pageContext,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
          ) {
            return _SquadGlassPage(
              animation: animation,
              style: SquadGlassStyle.sheet,
              reduce: reduce,
              glass: glassBackdrop,
              barrierDismissible: true,
              child: Builder(builder: builder),
            );
          },
    ),
  );
}
