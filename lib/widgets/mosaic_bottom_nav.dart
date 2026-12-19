import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'glass_mosaic_texture.dart';
import 'mosaic_tile.dart';

/// One destination in the mosaic bottom navigation.
class MosaicNavDestination {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const MosaicNavDestination({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

/// Floating "mosaic tile" bottom navigation for 3 to 5 destinations.
///
/// Layout model:
/// - Each slot has a weight: 1.55 when selected, 1.0 when not selected.
/// - The bar distributes width by those weights, so slots squeeze and expand
///   while the selected tile moves to its new place.
/// - A raised, slightly tilted mosaic tile glides over the bar. Its centre is
///   the weighted centre of the selected slot, interpolated between the old
///   and new selection with an ease-in-out curve.
/// - The tile leans into its travel direction and settles back with a small
///   overshoot, while icons cross-fade inside the tile.
class MosaicBottomNav extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onSelect;
  final List<MosaicNavDestination> destinations;

  /// Compact layout for landscape: shorter bar.
  final bool dense;

  const MosaicBottomNav({
    super.key,
    required this.currentIndex,
    required this.onSelect,
    required this.destinations,
    this.dense = false,
  });

  @override
  State<MosaicBottomNav> createState() => _MosaicBottomNavState();
}

class _MosaicBottomNavState extends State<MosaicBottomNav>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late int _from;
  late int _to;

  static const double _selectedWeight = 1.45;
  static const double _unselectedWeight = 1.0;
  static const double _tilt = -0.075; // about -4.3 degrees

  @override
  void initState() {
    super.initState();
    _from = widget.currentIndex;
    _to = widget.currentIndex;
    _controller = AnimationController(
      vsync: this,
      duration: AppMotion.navMorph,
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant MosaicBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _from = oldWidget.currentIndex;
      _to = widget.currentIndex;
      final bool reduce = AppMotion.reduceMotion(context);
      _controller.duration =
          reduce ? Duration.zero : AppMotion.navMorph;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _weightFor(int item, int selected) =>
      item == selected ? _selectedWeight : _unselectedWeight;

  double _flexFor(int item, double t) => _lerp(
        _weightFor(item, _from),
        _weightFor(item, _to),
        t,
      );

  /// Weighted centre fraction (0..1 of the bar width) of the selected slot
  /// for a given selection index.
  double _selectedCentreFraction(int selected) {
    final int n = widget.destinations.length;
    final double total =
        (n - 1) * _unselectedWeight + _selectedWeight;
    double before = 0;
    for (int i = 0; i < selected; i++) {
      before += _weightFor(i, selected);
    }
    final double centre = before + _selectedWeight / 2;
    return centre / total;
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);
    final int count = widget.destinations.length;
    if (count == 0) return const SizedBox.shrink();

    final double barHeight = widget.dense ? 44 : 50;
    const double headroom = 10;
    final double totalWeight =
        (count - 1) * _unselectedWeight + _selectedWeight;

    return SafeArea(
      top: false,
      minimum: EdgeInsets.only(bottom: widget.dense ? 4 : 6),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: widget.dense ? 72 : AppSpacing.md,
        ),
        child: SizedBox(
          height: barHeight + headroom,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double width = constraints.maxWidth;
              return AnimatedBuilder(
                animation: _controller,
                builder: (BuildContext context, _) {
                  final double raw = _controller.value.clamp(0.0, 1.0);
                  // Position uses an ease-in-out curve; the tile also pops
                  // with a small overshoot when the selection changes.
                  final double t = reduce
                      ? 1.0
                      : AppMotion.standard.transform(raw);
                  final double pop = reduce
                      ? 1.0
                      : Curves.easeOutBack.transform(
                          (raw / 0.6).clamp(0.0, 1.0),
                        );

                  final double fromCentre =
                      _selectedCentreFraction(_from) * width;
                  final double toCentre =
                      _selectedCentreFraction(_to) * width;
                  final double centre = _lerp(fromCentre, toCentre, t);
                  final double tileWidth =
                      width * _selectedWeight / totalWeight;
                  final double tileLeft = centre - tileWidth / 2;

                  final double travel =
                      ((toCentre - fromCentre) / width).clamp(-1.0, 1.0);
                  // Lean into the travel direction, then settle to the base
                  // tilt. A small extra wobble on the settle adds life.
                  final double wobble = reduce
                      ? 0.0
                      : math.sin(math.pi * raw) * travel * 0.06 +
                          math.sin(math.pi * 2 * raw) * 0.012 * (raw > 0.5 ? (1 - raw) : raw);
                  final double angle = reduce ? 0.0 : _tilt + wobble;
                  final double lift = reduce
                      ? 0.0
                      : math.sin(math.pi * raw) * 3.0;
                  final double tileScale =
                      reduce ? 1.0 : _lerp(0.90, 1.0, pop);

                  final int tileIndex = t < 0.5 ? _from : _to;
                  final double tileCrossFade =
                      (_from == _to) ? 1.0 : t;

                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // The glass bar line.
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: barHeight,
                        child: RepaintBoundary(
                          child: _NavBarBackground(dense: widget.dense),
                        ),
                      ),
                      // Slot row: flexes re-squeeze while the tile glides.
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: barHeight,
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.25,
                          child: Row(
                            children: List<Widget>.generate(count, (int i) {
                              final double flex = _flexFor(i, t);
                              final double selectedness =
                                  _lerp(_from == i ? 1.0 : 0.0,
                                      _to == i ? 1.0 : 0.0, t);
                              return Expanded(
                                flex: (flex * 1000).round(),
                                child: _NavSlot(
                                  destination: widget.destinations[i],
                                  dense: widget.dense,
                                  isActive: widget.currentIndex == i,
                                  selectedness: selectedness,
                                  onTap: () =>
                                      _handleTap(i),
                                ),
                              );
                            }),
                          ),
                        ),
                      ),
                      // Floating raised mosaic tile with perspective tilt.
                      Positioned(
                        left: tileLeft,
                        top: headroom - 6 - lift,
                        width: tileWidth,
                        height: barHeight + 4,
                        child: IgnorePointer(
                          child: ExcludeSemantics(
                            child: RepaintBoundary(
                            child: Transform.scale(
                              scale:
                                  widget.dense ? tileScale * 0.96 : tileScale,
                              child: Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.identity()
                                  ..setEntry(3, 2, 0.0014)
                                  ..rotateZ(angle),
                                child: _SelectedTile(
                                  destination:
                                      widget.destinations[tileIndex],
                                  dense: widget.dense,
                                  crossFade: tileCrossFade,
                                  from: widget.destinations[_from],
                                  to: widget.destinations[_to],
                                ),
                              ),
                            ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  void _handleTap(int index) {
    if (index == widget.currentIndex) return;
    HapticFeedback.lightImpact();
    widget.onSelect(index);
  }
}

class _NavBarBackground extends StatelessWidget {
  final bool dense;

  const _NavBarBackground({required this.dense});

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(dense ? 18 : 22);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xF2121B2C), Color(0xF20A111E)],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.10),
          width: 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x8C000000),
            blurRadius: 20,
            spreadRadius: -6,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: const Stack(
          children: [
            Positioned.fill(
              child: GlassMosaicOverlay(
                rightSideOnly: true,
                opacityMultiplier: 0.6,
                theme: GlassMosaicTheme.cyanTeal,
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppDepth.topSheen),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavSlot extends StatelessWidget {
  final MosaicNavDestination destination;
  final bool dense;
  final bool isActive;
  final double selectedness;
  final VoidCallback onTap;

  const _NavSlot({
    required this.destination,
    required this.dense,
    required this.isActive,
    required this.selectedness,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // The raised tile covers the active slot, so its own icon and label fade
    // out as the tile arrives and fade back in when it leaves.
    final double visibility = (1.0 - selectedness).clamp(0.0, 1.0);
    final double scale = 0.86 + 0.14 * visibility;

    return Semantics(
      selected: isActive,
      button: true,
      label: destination.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: dense ? 42 : 48,
            minWidth: 44,
          ),
          child: Center(
            child: Opacity(
              opacity: visibility,
              child: Transform.scale(
                scale: scale,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        destination.icon,
                        color: AppColors.textMuted,
                        size: dense ? 16 : 18,
                      ),
                      const SizedBox(height: 1),
                      Text(
                        destination.label,
                        maxLines: 1,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: dense ? 9 : 9.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectedTile extends StatelessWidget {
  final MosaicNavDestination destination;
  final MosaicNavDestination from;
  final MosaicNavDestination to;
  final double crossFade;
  final bool dense;

  const _SelectedTile({
    required this.destination,
    required this.from,
    required this.to,
    required this.crossFade,
    required this.dense,
  });

  @override
  Widget build(BuildContext context) {
    final double fade = crossFade.clamp(0.0, 1.0);
    return MosaicTile(
      borderRadius: 14,
      elevation: 2,
      accent: AppColors.cyanAccent,
      selected: true,
      padding: EdgeInsets.zero,
      mosaicVariant: 3,
      rightSideOnly: false,
      mosaicOpacity: 0.85,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.25,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Cross-fade and scale between old and new icons.
                  SizedBox(
                    width: dense ? 17 : 19,
                    height: dense ? 17 : 19,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Opacity(
                          opacity: 1.0 - fade,
                          child: Transform.scale(
                            scale: 0.8 + 0.2 * (1.0 - fade),
                            child: Icon(
                              from.activeIcon,
                              color: AppColors.cyanAccent,
                              size: dense ? 16 : 18,
                            ),
                          ),
                        ),
                        Opacity(
                          opacity: fade,
                          child: Transform.scale(
                            scale: 0.8 + 0.2 * fade,
                            child: Icon(
                              to.activeIcon,
                              color: AppColors.cyanAccent,
                              size: dense ? 16 : 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: dense ? 11 : 12,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Opacity(
                          opacity: 1.0 - fade,
                          child: Text(
                            from.label,
                            maxLines: 1,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: dense ? 9 : 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ),
                        Opacity(
                          opacity: fade,
                          child: Text(
                            to.label,
                            maxLines: 1,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: dense ? 9 : 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
