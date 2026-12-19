import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'glass_mosaic_texture.dart';
import 'pressable_scale.dart';

/// Signature My Squad glass panel: tonal surface, crisp border, lit top edge
/// and the floating glass mosaic tiles. Use it for panels, chips containers,
/// search bars and any box that should carry the mosaic identity.
class MosaicBox extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final double borderRadius;

  /// Base surface color. Defaults to navy surface at 86%.
  final Color? baseColor;

  /// Mosaic texture settings.
  final bool enableMosaic;
  final int mosaicVariant;
  final GlassMosaicTheme mosaicTheme;
  final Color? primaryTint;
  final double mosaicOpacity;
  final double mosaicDensity;
  final bool rightSideOnly;

  /// Border and depth.
  final Color? borderColor;
  final double borderOpacity;
  final Color? glowColor;
  final double glowOpacity;
  final bool showTopHighlight;
  final bool elevated;

  /// Interaction.
  final VoidCallback? onTap;
  final String? semanticLabel;

  const MosaicBox({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.borderRadius = AppRadii.card,
    this.baseColor,
    this.enableMosaic = true,
    this.mosaicVariant = 0,
    this.mosaicTheme = GlassMosaicTheme.cyanTeal,
    this.primaryTint,
    this.mosaicOpacity = 0.85,
    this.mosaicDensity = 1.0,
    this.rightSideOnly = false,
    this.borderColor,
    this.borderOpacity = 0.14,
    this.glowColor,
    this.glowOpacity = 0.18,
    this.showTopHighlight = true,
    this.elevated = true,
    this.onTap,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(borderRadius);
    final Color base = baseColor ?? AppColors.navySurface.withValues(alpha: 0.86);
    final Color accent = borderColor ?? AppColors.cyanAccent;

    final Widget box = RepaintBoundary(
      child: Container(
        width: width,
        height: height,
        margin: margin,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: !elevated
              ? null
              : [
                  if (glowColor != null)
                    BoxShadow(
                      color: glowColor!.withValues(alpha: glowOpacity),
                      blurRadius: 20,
                      spreadRadius: -3,
                      offset: const Offset(0, 8),
                    ),
                  const BoxShadow(
                    color: Color(0x52000000),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            children: [
              // Tonal surface with a light top-left and a deeper bottom-right.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.lerp(base, Colors.white, 0.06)!,
                        base,
                        Color.lerp(base, Colors.black, 0.12)!,
                      ],
                      stops: const [0.0, 0.5, 1.0],
                    ),
                  ),
                ),
              ),

              // Signature mosaic tiles.
              if (enableMosaic)
                Positioned.fill(
                  child: GlassMosaicOverlay(
                    variant: mosaicVariant,
                    theme: mosaicTheme,
                    primaryTint: primaryTint,
                    opacityMultiplier: mosaicOpacity,
                    density: mosaicDensity,
                    rightSideOnly: rightSideOnly,
                  ),
                ),

              // Soft top light.
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: AppDepth.topSheen),
                ),
              ),

              Padding(
                padding: padding ?? AppSpacing.cardPadding,
                child: child,
              ),

              // Crisp 1px border.
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      border: Border.all(
                        color: accent.withValues(alpha: borderOpacity),
                        width: 1,
                      ),
                    ),
                  ),
                ),
              ),

              // Specular top edge line.
              if (showTopHighlight)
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
        ),
      ),
    );

    if (onTap != null) {
      return SquadPressable(
        onTap: onTap,
        semanticLabel: semanticLabel,
        child: box,
      );
    }

    return box;
  }
}
