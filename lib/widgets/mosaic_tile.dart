import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'glass_mosaic_texture.dart';
import 'tactile.dart';

/// One reusable card surface built on the My Squad mosaic identity.
///
/// Layers, back to front:
/// 1. Soft layered drop shadow (plus a faint accent glow for level 2 and 3).
/// 2. Tonal surface gradient, lit from the top left, shaded at the bottom right.
/// 3. Floating glass mosaic tiles ([GlassMosaicOverlay]).
/// 4. A soft top sheen and a thin specular top-edge line.
/// 5. The child content, then a crisp 1px inner border.
///
/// Pressing the tile squashes it to [pressedScale] (0.98 by default) with a
/// spring rebound and lowers the shadow. No blur filters are used, so the
/// widget stays cheap to paint.
class MosaicTile extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;

  /// Corner radius. Defaults to [AppRadii.card].
  final double borderRadius;

  /// Accent for the border, selected state and glow.
  final Color? accent;

  /// Base surface colour. Defaults to the theme surface.
  final Color? baseColor;

  /// Depth level 0..3. 0 is flat, 3 floats above the page.
  final int elevation;

  // Mosaic texture controls.
  final bool enableMosaic;
  final int mosaicVariant;
  final bool rightSideOnly;
  final double mosaicOpacity;

  // Interaction.
  final VoidCallback? onTap;
  final String? semanticLabel;
  final bool selected;
  final double pressedScale;
  final bool showHighlight;

  const MosaicTile({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.borderRadius = AppRadii.card,
    this.accent,
    this.baseColor,
    this.elevation = 1,
    this.enableMosaic = true,
    this.mosaicVariant = 0,
    this.rightSideOnly = true,
    this.mosaicOpacity = 0.5,
    this.onTap,
    this.semanticLabel,
    this.selected = false,
    this.pressedScale = 0.98,
    this.showHighlight = true,
  });

  List<BoxShadow> _shadows(double press) {
    final int level = elevation.clamp(0, 3);
    // Pressed: drop one level and fade the shadow so the tile feels pushed in.
    final int effective = press > 0.5 ? (level - 1).clamp(0, 3) : level;
    final double opacity = 1.0 - (1.0 - 0.55) * press;

    List<BoxShadow> base;
    switch (effective) {
      case 0:
        base = const [];
        break;
      case 1:
        base = AppElevation.level1;
        break;
      case 2:
        base = AppElevation.level2;
        break;
      default:
        base = AppElevation.level3;
    }

    final List<BoxShadow> out = base
        .map(
          (BoxShadow s) => BoxShadow(
            color: s.color.withValues(alpha: s.color.a * opacity),
            blurRadius: s.blurRadius,
            offset: s.offset,
          ),
        )
        .toList();

    final Color? accentColor = accent;
    if (accentColor != null && effective >= 2) {
      out.add(
        BoxShadow(
          color: accentColor.withValues(
            alpha: (selected ? 0.24 : 0.10) * opacity,
          ),
          blurRadius: 24,
          spreadRadius: -6,
          offset: const Offset(0, 8),
        ),
      );
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color accentColor = accent ?? AppColors.cyanAccent;
    final Color base =
        baseColor ??
        (isDark
            ? AppColors.navySurface.withValues(alpha: 0.94)
            : theme.colorScheme.surfaceContainerLow);
    final BorderRadius radius = BorderRadius.circular(borderRadius);
    final double borderAlpha = selected ? 0.68 : (elevation >= 3 ? 0.22 : 0.12);

    final Widget surface = ClipRRect(
      borderRadius: radius,
      child: Stack(
        children: [
          // Tonal gradient: lit top-left, deeper bottom-right.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(base, Colors.white, 0.07)!,
                    base,
                    Color.lerp(base, Colors.black, 0.14)!,
                  ],
                  stops: const [0.0, 0.52, 1.0],
                ),
              ),
            ),
          ),
          if (enableMosaic)
            Positioned.fill(
              child: GlassMosaicOverlay(
                variant: mosaicVariant,
                primaryTint: accent,
                opacityMultiplier: mosaicOpacity,
                rightSideOnly: rightSideOnly,
              ),
            ),
          if (showHighlight)
            const Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: AppDepth.topSheen),
                ),
              ),
            ),
          Padding(padding: padding ?? AppSpacing.cardPadding, child: child),
          // Crisp inner border.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(
                    color: accentColor.withValues(alpha: borderAlpha),
                    width: selected ? 1.3 : 1,
                  ),
                ),
              ),
            ),
          ),
          if (showHighlight)
            Positioned(
              top: 0,
              left: 18,
              right: 18,
              child: IgnorePointer(
                child: Container(
                  height: 1,
                  decoration: const BoxDecoration(
                    gradient: AppDepth.topHighlightLine,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    final TactileSpec spec = pressedScale > 0.979 && pressedScale < 0.981
        ? TactileSpec.card
        : TactileSpec.fromScale(pressedScale, base: TactileSpec.card);

    Widget tile = TactilePressable(
      onTap: onTap,
      enabled: onTap != null,
      spec: spec,
      semanticLabel: semanticLabel,
      selected: selected,
      excludeSemantics: semanticLabel != null,
      hapticType: TactileHaptic.selection,
      builder: (BuildContext context, double press) {
        return RepaintBoundary(
          child: Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: _shadows(press),
            ),
            child: surface,
          ),
        );
      },
    );

    if (margin != null) {
      tile = Padding(padding: margin!, child: tile);
    }

    return tile;
  }
}
