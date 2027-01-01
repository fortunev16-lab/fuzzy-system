import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../models/explore_promo.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'explore_detail_view.dart';
import 'explore_morph.dart';
import 'explore_visuals.dart';

/// Opens the full-screen Explore spotlight with the morph transition.
/// Falls back to a simple fade when the system asks to reduce motion.
Future<void> showExploreDetailMorph(
  BuildContext context,
  ExploreMorphSource source,
) {
  final bool reduceMotion = AppMotion.reduceMotion(context);
  return Navigator.of(
    context,
  ).push(ExploreDetailRoute(source: source, reduceMotion: reduceMotion));
}

class ExploreDetailRoute extends PageRoute<void> {
  final ExploreMorphSource source;
  final bool reduceMotion;
  final ValueNotifier<bool> _settled;
  bool _disposed = false;

  ExploreDetailRoute({required this.source, required this.reduceMotion})
      : _settled = ValueNotifier<bool>(reduceMotion);

  @override
  bool get opaque => false;

  @override
  Color? get barrierColor => Colors.transparent;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration =>
      reduceMotion ? AppMotion.medium : AppMotion.morph;

  @override
  Duration get reverseTransitionDuration =>
      reduceMotion ? AppMotion.medium : AppMotion.morphReverse;

  @override
  void install() {
    super.install();
    controller?.addStatusListener(_onStatusChanged);
  }

  void _onStatusChanged(AnimationStatus status) {
    if (reduceMotion || _disposed) return;
    if (status == AnimationStatus.completed) {
      // Keep the flying overlay for the final frame, then hand over to the
      // page's own image and title in the next frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) _settled.value = true;
      });
    } else if (status == AnimationStatus.reverse ||
        status == AnimationStatus.dismissed) {
      _settled.value = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    controller?.removeStatusListener(_onStatusChanged);
    _settled.dispose();
    super.dispose();
  }

  void _onDragStart() {
    final AnimationController? c = controller;
    if (c == null || reduceMotion) return;
    c.stop();
  }

  void _onDragUpdate(double fraction) {
    final AnimationController? c = controller;
    if (c == null || reduceMotion) return;
    c.value = (c.value - fraction).clamp(0.0, 1.0);
  }

  void _onDragEnd(double velocity) {
    final AnimationController? c = controller;
    if (c == null || reduceMotion) return;
    if (c.value < 0.62 || velocity > 700) {
      navigator?.maybePop();
    } else {
      c.forward();
    }
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return ExploreDetailView(
      source: source,
      settled: _settled,
      reduceMotion: reduceMotion,
      revealAnimation: reduceMotion ? null : controller,
      onDismissDragStart: _onDragStart,
      onDismissDragUpdate: _onDragUpdate,
      onDismissDragEnd: _onDragEnd,
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (reduceMotion) {
      final CurvedAnimation curved = CurvedAnimation(
        parent: animation,
        curve: AppMotion.easeOut,
      );
      return FadeTransition(opacity: curved, child: child);
    }
    final AnimationController? c = controller;
    if (c == null) return child;
    return _ExploreMorphTransition(
      controller: c,
      settled: _settled,
      source: source,
      child: child,
    );
  }
}

class _ExploreMorphTransition extends StatelessWidget {
  final AnimationController controller;
  final ValueNotifier<bool> settled;
  final ExploreMorphSource source;
  final Widget child;

  const _ExploreMorphTransition({
    required this.controller,
    required this.settled,
    required this.source,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final ExploreDetailMetrics metrics = ExploreDetailMetrics.of(
      context,
      source.promo.title,
    );
    final ExplorePromo promo = source.promo;
    final ExploreCategoryStyle style = ExploreCategoryStyle.of(
      promo.category,
      palette: AppPaletteScope.of(context),
    );
    final Widget image = ExploreImage(
      src: promo.imageUrl,
      fallbackAccent: style.accent,
    );

    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[controller, settled]),
      child: child,
      builder: (BuildContext context, Widget? child) {
        final double raw = controller.value.clamp(0.0, 1.0);
        final double t =
            AppMotion.emphasizedDecelerate.transform(raw).clamp(0.0, 1.0);
        final Rect full = Offset.zero & metrics.screen;
        final Rect surfaceRect = Rect.lerp(source.imageRect, full, t)!;
        final BorderRadius radius = BorderRadius.lerp(
          BorderRadius.circular(source.cornerRadius),
          BorderRadius.zero,
          t,
        )!;
        final bool showFlying = !settled.value;

        return Stack(
          fit: StackFit.expand,
          children: [
            // Dim scrim that eases in behind the expanding surface.
            IgnorePointer(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.66 * t),
              ),
            ),
            // Expanding surface: card image rect to full screen, radius to 0.
            Positioned.fromRect(
              rect: surfaceRect,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45 * t),
                      blurRadius: 36,
                      spreadRadius: -6,
                      offset: const Offset(0, 16),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: radius,
                  child: ColoredBox(
                    color: AppColors.deepNavy,
                    child: OverflowBox(
                      minWidth: metrics.screen.width,
                      maxWidth: metrics.screen.width,
                      minHeight: metrics.screen.height,
                      maxHeight: metrics.screen.height,
                      alignment: Alignment.topLeft,
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
            if (showFlying) ..._buildFlying(metrics, t, image),
          ],
        );
      },
    );
  }

  List<Widget> _buildFlying(
    ExploreDetailMetrics metrics,
    double t,
    Widget image,
  ) {
    final ExplorePromo promo = source.promo;
    final Rect imageRect = Rect.lerp(source.imageRect, metrics.imageRect, t)!;
    final BorderRadius imageRadius = BorderRadius.lerp(
      BorderRadius.circular(source.cornerRadius),
      BorderRadius.zero,
      t,
    )!;
    final Rect titleRect = Rect.lerp(source.titleRect, metrics.titleRect, t)!;

    final TextStyle titleStyle = TextStyle(
      fontFamily: AppFonts.display,
      fontSize: lerpDouble(
        source.titleStyle.fontSize ?? 14,
        metrics.titleStyle.fontSize ?? 26,
        t,
      ),
      fontWeight: FontWeight.lerp(
        source.titleStyle.fontWeight,
        metrics.titleStyle.fontWeight,
        t,
      ),
      height: lerpDouble(
        source.titleStyle.height ?? 1.2,
        metrics.titleStyle.height ?? 1.14,
        t,
      ),
      letterSpacing: lerpDouble(
        source.titleStyle.letterSpacing ?? 0,
        metrics.titleStyle.letterSpacing ?? 0,
        t,
      ),
      color: AppColors.textPrimary,
    );

    return <Widget>[
      Positioned.fromRect(
        rect: imageRect,
        child: IgnorePointer(
          child: ClipRRect(
            borderRadius: imageRadius,
            child: Stack(
              fit: StackFit.expand,
              children: [
                image,
                const DecoratedBox(
                  decoration: BoxDecoration(gradient: exploreImageFade),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.45 * t),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.5],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      Positioned(
        left: titleRect.left,
        top: titleRect.top,
        width: titleRect.width,
        child: IgnorePointer(
          child: Text(
            promo.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: titleStyle,
          ),
        ),
      ),
    ];
  }
}
