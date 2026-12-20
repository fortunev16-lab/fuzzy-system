import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../theme/app_typography.dart';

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

/// Floating frosted-glass bottom dock for 3 to 5 destinations.
///
/// Layout model:
/// - A level, contained frosted capsule with a fixed corner radius and a
///   subtle cyan-tinted border. All layers are clipped inside the dock.
/// - Faint rounded-square mosaic tiles sit inside the dock background.
/// - A level, inset frosted mosaic capsule glides behind the active slot
///   (360ms, [Curves.easeOutBack]) and holds two tiny inset accent tiles.
/// - The active icon lifts and scales to 1.08x in electric cyan and its
///   label turns bold white. Inactive tabs stay muted.
class MosaicBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onSelect;
  final List<MosaicNavDestination> destinations;

  /// Compact layout for landscape: shorter dock.
  final bool dense;

  const MosaicBottomNav({
    super.key,
    required this.currentIndex,
    required this.onSelect,
    required this.destinations,
    this.dense = false,
  });

  static const Color _inactiveColor = Color(0xFF8E9DB2);
  static const Color _mintRim = Color(0xFF6EE7CE);
  static const Duration _capsuleMotion = Duration(milliseconds: 360);
  static const Duration _iconMotion = Duration(milliseconds: 280);
  static const Curve _iconCurve = Curves.easeOutCubic;

  void _handleTap(int index) {
    if (index == currentIndex) return;
    HapticFeedback.lightImpact();
    onSelect(index);
  }

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);
    final int count = destinations.length;
    if (count == 0) return const SizedBox.shrink();

    final double dockHeight = dense ? 52 : 66;
    const double cornerRadius = 24;
    const double inset = 5;

    return SafeArea(
      top: false,
      minimum: EdgeInsets.only(bottom: dense ? 4 : 8),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: dense ? 72 : AppSpacing.md,
        ),
        child: SizedBox(
          height: dockHeight,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double width = constraints.maxWidth;
              final double slotWidth = width / count;
              final double capsuleWidth = slotWidth - inset * 2;
              final double capsuleLeft = currentIndex * slotWidth + inset;
              const BorderRadius dockRadius =
                  BorderRadius.all(Radius.circular(cornerRadius));

              return DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: dockRadius,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.cyanAccent.withValues(alpha: 0.10),
                      blurRadius: 26,
                      spreadRadius: -8,
                      offset: const Offset(0, 10),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.48),
                      blurRadius: 22,
                      spreadRadius: -4,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: dockRadius,
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: Stack(
                      children: [
                        // Frosted dock surface.
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  const Color(0xFF16233A)
                                      .withValues(alpha: 0.80),
                                  const Color(0xFF0B1322)
                                      .withValues(alpha: 0.86),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Signature mosaic texture inside the dock.
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _DockMosaicPainter(dense: dense),
                            ),
                          ),
                        ),

                        // Soft top sheen.
                        const Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration:
                                  BoxDecoration(gradient: AppDepth.topSheen),
                            ),
                          ),
                        ),

                        // Sliding inset active capsule, behind the tabs.
                        AnimatedPositioned(
                          duration: reduce ? Duration.zero : _capsuleMotion,
                          curve: reduce ? Curves.linear : Curves.easeOutBack,
                          left: capsuleLeft,
                          top: inset,
                          bottom: inset,
                          width: capsuleWidth,
                          child: IgnorePointer(
                            child: ExcludeSemantics(
                              child: RepaintBoundary(
                                child: _ActiveCapsule(dense: dense),
                              ),
                            ),
                          ),
                        ),

                        // Tab slots.
                        Positioned.fill(
                          child: MediaQuery.withClampedTextScaling(
                            maxScaleFactor: 1.2,
                            child: Row(
                              children: List<Widget>.generate(count, (int i) {
                                final bool active = currentIndex == i;
                                final MosaicNavDestination destination =
                                    destinations[i];
                                return Expanded(
                                  child: _NavSlot(
                                    destination: destination,
                                    dense: dense,
                                    isActive: active,
                                    iconMotion: reduce
                                        ? Duration.zero
                                        : _iconMotion,
                                    iconCurve: _iconCurve,
                                    onTap: () => _handleTap(i),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),

                        // Cyan-tinted 1px rim, clipped with the dock.
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: dockRadius,
                                border: Border.all(
                                  color: AppColors.cyanAccent
                                      .withValues(alpha: 0.32),
                                  width: 1,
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
          ),
        ),
      ),
    );
  }
}

/// Level, inset frosted mosaic capsule that sits behind the active tab.
class _ActiveCapsule extends StatelessWidget {
  final bool dense;

  const _ActiveCapsule({required this.dense});

  @override
  Widget build(BuildContext context) {
    const BorderRadius radius = BorderRadius.all(Radius.circular(19));

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              stops: [0.0, 0.5, 1.0],
              colors: [
                Color(0x3D2DD4E8),
                Color(0x2616B8A6),
                Color(0x146EE7CE),
              ],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Soft diagonal glass sheen.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment(-1.0, -1.0),
                    end: Alignment(1.0, 1.0),
                    stops: [0.0, 0.36, 0.58, 1.0],
                    colors: [
                      Color(0x2EFFFFFF),
                      Color(0x0AFFFFFF),
                      Color(0x0DFFFFFF),
                      Color(0x14FFFFFF),
                    ],
                  ),
                ),
              ),

              // Tiny inset mosaic accent tiles.
              Positioned(
                right: dense ? 6 : 9,
                top: dense ? 5 : 7,
                child: Transform.rotate(
                  angle: 0.22,
                  child: _InsetAccentTile(
                    size: dense ? 13 : 17,
                    tint: AppColors.cyanAccent,
                  ),
                ),
              ),
              Positioned(
                left: dense ? 6 : 8,
                bottom: dense ? 5 : 8,
                child: Transform.rotate(
                  angle: -0.16,
                  child: _InsetAccentTile(
                    size: dense ? 10 : 13,
                    tint: AppColors.mintAccent,
                  ),
                ),
              ),

              // Mint-cyan 1px rim.
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.fromBorderSide(
                    BorderSide(
                      color: MosaicBottomNav._mintRim.withValues(alpha: 0.70),
                      width: 1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A very small frosted mosaic square tucked inside the active capsule.
class _InsetAccentTile extends StatelessWidget {
  final double size;
  final Color tint;

  const _InsetAccentTile({required this.size, required this.tint});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tint.withValues(alpha: 0.26),
            tint.withValues(alpha: 0.05),
          ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.26),
          width: 0.8,
        ),
      ),
    );
  }
}

/// One tab in the dock. The active tab lifts and scales its icon and shows
/// a bold white label; inactive tabs stay muted.
class _NavSlot extends StatelessWidget {
  final MosaicNavDestination destination;
  final bool dense;
  final bool isActive;
  final Duration iconMotion;
  final Curve iconCurve;
  final VoidCallback onTap;

  const _NavSlot({
    required this.destination,
    required this.dense,
    required this.isActive,
    required this.iconMotion,
    required this.iconCurve,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color color =
        isActive ? AppColors.cyanAccent : MosaicBottomNav._inactiveColor;

    return Semantics(
      selected: isActive,
      button: true,
      label: destination.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: dense ? 44 : 56, minWidth: 44),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  scale: isActive ? 1.08 : 1.0,
                  duration: iconMotion,
                  curve: iconCurve,
                  child: AnimatedContainer(
                    duration: iconMotion,
                    curve: iconCurve,
                    transform: Matrix4.translationValues(
                      0,
                      isActive ? -1.5 : 0.0,
                      0,
                    ),
                    child: Icon(
                      isActive ? destination.activeIcon : destination.icon,
                      color: color,
                      size: dense ? 19 : 22,
                    ),
                  ),
                ),
                SizedBox(height: dense ? 1 : 3),
                AnimatedDefaultTextStyle(
                  duration: iconMotion,
                  curve: iconCurve,
                  style: TextStyle(
                    fontFamily: AppFonts.body,
                    color: isActive ? Colors.white : MosaicBottomNav._inactiveColor,
                    fontSize: dense ? 9.5 : 11,
                    height: 1.1,
                    fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                    letterSpacing: 0.1,
                    decoration: TextDecoration.none,
                  ),
                  child: Text(
                    destination.label,
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints subtle translucent rounded-square mosaic tiles inside the dock:
/// faint cyan-tinted glass fills, 0.8px luminous borders and a diagonal
/// specular sheen. Kept low-contrast so the tab labels stay clear.
class _DockMosaicPainter extends CustomPainter {
  final bool dense;

  const _DockMosaicPainter({required this.dense});

  // (x fraction, y fraction, size fraction of height, rotation radians, tint index)
  static const List<List<double>> _tiles = [
    [0.14, 0.42, 0.56, 0.10, 0],
    [0.30, 0.74, 0.42, -0.14, 1],
    [0.45, 0.28, 0.48, 0.16, 0],
    [0.66, 0.66, 0.54, -0.08, 1],
    [0.84, 0.36, 0.46, 0.12, 0],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final double scale = dense ? 0.85 : 1.0;
    const List<Color> tints = [
      AppColors.cyanAccent,
      AppColors.tealSoft,
    ];

    for (int i = 0; i < _tiles.length; i++) {
      final List<double> d = _tiles[i];
      final double cx = d[0] * size.width;
      final double cy = d[1] * size.height;
      final double tileSize = d[2] * size.height * (1.18 * scale);
      final double rotation = d[3];
      final Color tint = tints[d[4].toInt() % tints.length];
      // Fade the tiles that sit near the rounded ends.
      final double edge = math.min(cx, size.width - cx) / 60.0;
      final double alpha = (0.55 * edge.clamp(0.35, 1.0)).clamp(0.2, 0.55);

      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(rotation);
      final Rect rect = Rect.fromCenter(
        center: Offset.zero,
        width: tileSize,
        height: tileSize,
      );
      final RRect rrect = RRect.fromRectAndRadius(
        rect,
        Radius.circular(tileSize * 0.26),
      );

      // Frosted tinted fill.
      final Paint fill = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tint.withValues(alpha: 0.13 * alpha),
            tint.withValues(alpha: 0.035 * alpha),
          ],
        ).createShader(rect);
      canvas.drawRRect(rrect, fill);

      // Diagonal specular sheen band.
      canvas.save();
      canvas.clipRRect(rrect);
      final Paint sheen = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.34, 0.46, 0.6, 1.0],
          colors: [
            Colors.white.withValues(alpha: 0.0),
            Colors.white.withValues(alpha: 0.10 * alpha),
            Colors.white.withValues(alpha: 0.16 * alpha),
            Colors.white.withValues(alpha: 0.03 * alpha),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(rect);
      canvas.drawRect(rect, sheen);
      canvas.restore();

      // 0.8px luminous border.
      final Paint border = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.30 * alpha + 0.06),
            tint.withValues(alpha: 0.22 * alpha + 0.04),
            Colors.white.withValues(alpha: 0.04),
          ],
        ).createShader(rect);
      canvas.drawRRect(rrect, border);

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _DockMosaicPainter oldDelegate) =>
      oldDelegate.dense != dense;
}
