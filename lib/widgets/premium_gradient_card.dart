import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'glass_mosaic_texture.dart';
import 'pressable_scale.dart';

/// Categories for My Squad Global premium gradient card system.
enum PremiumCardCategory {
  music,
  shop,
  app,
  weeklyStreak,
  gaming,
  communityInvite,
  art,
  spotlightTeal,
}

/// Palette definition for a card category.
class CardGradientPalette {
  final Color baseDark;
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color borderColor;
  final Color glowColor;

  const CardGradientPalette({
    required this.baseDark,
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.borderColor,
    required this.glowColor,
  });

  /// Music cards: deep indigo and electric violet.
  static const CardGradientPalette music = CardGradientPalette(
    baseDark: Color(0xFF0D1024),
    primary: Color(0xFF1B2154),
    secondary: Color(0xFF5730A8),
    accent: Color(0xFF8A5BE0),
    borderColor: Color(0xFF8A5BE0),
    glowColor: Color(0xFF5730A8),
  );

  /// Shop cards: dark bronze and warm amber.
  static const CardGradientPalette shop = CardGradientPalette(
    baseDark: Color(0xFF1B130B),
    primary: Color(0xFF3B2A17),
    secondary: Color(0xFFA55B16),
    accent: Color(0xFFF0A63A),
    borderColor: Color(0xFFF0A63A),
    glowColor: Color(0xFFA55B16),
  );

  /// App promotion cards: midnight blue and cobalt.
  static const CardGradientPalette app = CardGradientPalette(
    baseDark: Color(0xFF0A172C),
    primary: Color(0xFF142F60),
    secondary: Color(0xFF1A5FAE),
    accent: Color(0xFF4DA3F0),
    borderColor: Color(0xFF4DA3F0),
    glowColor: Color(0xFF1A5FAE),
  );

  /// Weekly activity and streak cards: deep teal and soft aqua.
  static const CardGradientPalette weeklyStreak = CardGradientPalette(
    baseDark: Color(0xFF0A2028),
    primary: Color(0xFF103E4C),
    secondary: Color(0xFF0C8790),
    accent: Color(0xFF38CFC6),
    borderColor: Color(0xFF38CFC6),
    glowColor: Color(0xFF0C8790),
  );

  /// Gaming cards: deep navy and cyan-blue.
  static const CardGradientPalette gaming = CardGradientPalette(
    baseDark: Color(0xFF0A1226),
    primary: Color(0xFF1A2854),
    secondary: Color(0xFF2C54AE),
    accent: Color(0xFF4AA6CC),
    borderColor: Color(0xFF4AA6CC),
    glowColor: Color(0xFF2C54AE),
  );

  /// Community and invitation cards: deep violet and indigo.
  static const CardGradientPalette communityInvite = CardGradientPalette(
    baseDark: Color(0xFF171030),
    primary: Color(0xFF33235F),
    secondary: Color(0xFF4F3AA6),
    accent: Color(0xFF5B8FD0),
    borderColor: Color(0xFF7A63D8),
    glowColor: Color(0xFF33235F),
  );

  /// Art / Creator cards: deep plum and rose.
  static const CardGradientPalette art = CardGradientPalette(
    baseDark: Color(0xFF1A0B15),
    primary: Color(0xFF301225),
    secondary: Color(0xFF721541),
    accent: Color(0xFFD05A8C),
    borderColor: Color(0xFFD05A8C),
    glowColor: Color(0xFF721541),
  );

  /// Spotlight / New Release Teal.
  static const CardGradientPalette spotlightTeal = CardGradientPalette(
    baseDark: Color(0xFF062127),
    primary: Color(0xFF0D4852),
    secondary: Color(0xFF0E7C94),
    accent: Color(0xFF4AE0F4),
    borderColor: Color(0xFF4AE0F4),
    glowColor: Color(0xFF0D9488),
  );

  static CardGradientPalette of(PremiumCardCategory category) {
    switch (category) {
      case PremiumCardCategory.music:
        return music;
      case PremiumCardCategory.shop:
        return shop;
      case PremiumCardCategory.app:
        return app;
      case PremiumCardCategory.weeklyStreak:
        return weeklyStreak;
      case PremiumCardCategory.gaming:
        return gaming;
      case PremiumCardCategory.communityInvite:
        return communityInvite;
      case PremiumCardCategory.art:
        return art;
      case PremiumCardCategory.spotlightTeal:
        return spotlightTeal;
    }
  }
}

/// A refined glass card with a deep tonal gradient, a soft radial light,
/// a single muted wave ribbon, a fine halo border and a lit top edge.
class PremiumGradientCard extends StatelessWidget {
  final Widget child;
  final PremiumCardCategory category;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final int waveVariant;
  final VoidCallback? onTap;
  final double borderOpacity;
  final double shadowOpacity;
  final bool enableGlow;
  final bool enableGlassMosaic;
  final bool enablePressScale;
  final String? semanticLabel;

  const PremiumGradientCard({
    super.key,
    required this.child,
    this.category = PremiumCardCategory.music,
    this.borderRadius = AppRadii.card,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.waveVariant = 0,
    this.onTap,
    this.borderOpacity = 0.22,
    this.shadowOpacity = 0.16,
    this.enableGlow = true,
    this.enableGlassMosaic = true,
    this.enablePressScale = true,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final CardGradientPalette palette = CardGradientPalette.of(category);
    final BorderRadius radius = BorderRadius.circular(borderRadius);

    final Widget card = RepaintBoundary(
      child: Container(
        width: width,
        height: height,
        margin: margin,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: enableGlow
              ? AppDepth.glow(palette.glowColor, opacity: shadowOpacity)
              : AppDepth.ambient,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            children: [
              // Layer 1: Deep tonal base gradient.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: _getBaseBegin(waveVariant),
                      end: _getBaseEnd(waveVariant),
                      colors: [
                        Color.lerp(palette.primary, palette.baseDark, 0.15)!,
                        palette.baseDark,
                      ],
                    ),
                  ),
                ),
              ),

              // Layer 2: Soft top light for a lit glass edge.
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: AppDepth.topSheen),
                ),
              ),

              // Layer 3: Ambient radial lighting.
              Positioned.fill(
                child: CustomPaint(
                  painter: _AmbientRadialPainter(
                    primaryColor: palette.secondary,
                    accentColor: palette.accent,
                    variant: waveVariant,
                  ),
                ),
              ),

              // Layer 4: Single restrained organic wave ribbon.
              Positioned.fill(
                child: CustomPaint(
                  painter: _FluidWavePainter(
                    palette: palette,
                    variant: waveVariant,
                  ),
                ),
              ),

              // Layer 5: Barely-there floating glass mosaic tiles.
              if (enableGlassMosaic)
                Positioned.fill(
                  child: GlassMosaicOverlay(
                    variant: waveVariant,
                    theme: _getMosaicTheme(category),
                    primaryTint: palette.accent,
                    opacityMultiplier: 0.42,
                    density: 0.7,
                  ),
                ),

              // Layer 6: Readability scrim at the bottom edge.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.06),
                        Colors.black.withValues(alpha: 0.22),
                      ],
                      stops: const [0.0, 0.62, 1.0],
                    ),
                  ),
                ),
              ),

              // Layer 7: Card content.
              Padding(
                padding: padding ?? const EdgeInsets.all(16),
                child: child,
              ),

              // Layer 8: Fine category-tinted glass border.
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      border: Border.all(
                        color: palette.borderColor.withValues(
                          alpha: borderOpacity,
                        ),
                        width: 1.0,
                      ),
                    ),
                  ),
                ),
              ),

              // Layer 9: Specular highlight along the top edge.
              Positioned(
                top: 0,
                left: 20,
                right: 20,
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
        pressedScale: enablePressScale ? 0.975 : 1.0,
        semanticLabel: semanticLabel,
        child: card,
      );
    }

    return card;
  }

  GlassMosaicTheme _getMosaicTheme(PremiumCardCategory cat) {
    switch (cat) {
      case PremiumCardCategory.music:
      case PremiumCardCategory.art:
      case PremiumCardCategory.communityInvite:
        return GlassMosaicTheme.purplePink;
      case PremiumCardCategory.shop:
        return GlassMosaicTheme.goldAmber;
      case PremiumCardCategory.app:
      case PremiumCardCategory.gaming:
        return GlassMosaicTheme.deepBlue;
      case PremiumCardCategory.weeklyStreak:
      case PremiumCardCategory.spotlightTeal:
        return GlassMosaicTheme.cyanTeal;
    }
  }

  Alignment _getBaseBegin(int variant) {
    switch (variant % 4) {
      case 1:
        return Alignment.topRight;
      case 2:
        return Alignment.bottomLeft;
      case 3:
        return Alignment.centerLeft;
      default:
        return Alignment.topLeft;
    }
  }

  Alignment _getBaseEnd(int variant) {
    switch (variant % 4) {
      case 1:
        return Alignment.bottomLeft;
      case 2:
        return Alignment.topRight;
      case 3:
        return Alignment.centerRight;
      default:
        return Alignment.bottomRight;
    }
  }
}

/// Paints soft ambient radial glows behind the content to create depth.
class _AmbientRadialPainter extends CustomPainter {
  final Color primaryColor;
  final Color accentColor;
  final int variant;

  _AmbientRadialPainter({
    required this.primaryColor,
    required this.accentColor,
    required this.variant,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;

    final Offset center1;
    switch (variant % 3) {
      case 1:
        center1 = Offset(size.width * 0.88, size.height * 0.10);
        break;
      case 2:
        center1 = Offset(size.width * 0.12, size.height * 0.08);
        break;
      default:
        center1 = Offset(size.width * 0.92, size.height * 0.18);
    }

    final Paint paint1 = Paint()
      ..shader = RadialGradient(
        center: Alignment(
          (center1.dx / size.width) * 2 - 1,
          (center1.dy / size.height) * 2 - 1,
        ),
        radius: 0.82,
        colors: [
          primaryColor.withValues(alpha: 0.26),
          primaryColor.withValues(alpha: 0.08),
          Colors.transparent,
        ],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, paint1);

    final Paint paint2 = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.85, 0.9),
        radius: 0.75,
        colors: [accentColor.withValues(alpha: 0.16), Colors.transparent],
      ).createShader(rect);
    canvas.drawRect(rect, paint2);
  }

  @override
  bool shouldRepaint(covariant _AmbientRadialPainter oldDelegate) {
    return oldDelegate.primaryColor != primaryColor ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.variant != variant;
  }
}

/// Paints one soft flowing wave ribbon and a luminous crest line.
class _FluidWavePainter extends CustomPainter {
  final CardGradientPalette palette;
  final int variant;

  _FluidWavePainter({required this.palette, required this.variant});

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final int v = variant % 4;

    final Path wave = Path();
    switch (v) {
      case 0:
        wave.moveTo(w * 0.25, 0);
        wave.cubicTo(
          w * 0.72,
          h * 0.32,
          w * 0.42,
          h * 0.78,
          w * 1.06,
          h * 0.84,
        );
        wave.lineTo(w, 0);
        break;
      case 1:
        wave.moveTo(0, h * 0.88);
        wave.cubicTo(w * 0.36, h * 0.98, w * 0.56, h * 0.44, w, h * 0.32);
        wave.lineTo(w, 0);
        wave.lineTo(0, 0);
        break;
      case 2:
        wave.moveTo(0, h * 0.62);
        wave.cubicTo(w * 0.32, h * 0.34, w * 0.68, h * 0.74, w, h * 0.42);
        wave.lineTo(w, h);
        wave.lineTo(0, h);
        break;
      default:
        wave.moveTo(w * 0.12, h);
        wave.cubicTo(w * 0.40, h * 0.52, w * 0.78, h * 0.62, w, h * 0.16);
        wave.lineTo(w, h);
    }
    wave.close();

    final Paint fill = Paint()
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          palette.secondary.withValues(alpha: 0.22),
          palette.accent.withValues(alpha: 0.07),
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawPath(wave, fill);

    final Paint crest = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          palette.accent.withValues(alpha: 0.34),
          palette.accent.withValues(alpha: 0.06),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(wave, crest);
  }

  @override
  bool shouldRepaint(covariant _FluidWavePainter oldDelegate) {
    return oldDelegate.palette != palette || oldDelegate.variant != variant;
  }
}
