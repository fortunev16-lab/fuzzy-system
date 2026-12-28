import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'tactile.dart';

/// Signature primary call-to-action button. Luminous cyan fill with a soft
/// halo, tactile press squish, loading spinner and disabled state.
class SquadPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool isLoading;
  final bool expand;
  final double height;
  final double borderRadius;
  final List<Color>? colors;

  const SquadPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.isLoading = false,
    this.expand = true,
    this.height = 52,
    this.borderRadius = AppRadii.button,
    this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && !isLoading;
    final Color foreground = enabled ? AppColors.onAccent : AppColors.textMuted;
    final Color accent = colors?.first ?? AppColors.cyanAccent;

    final Widget face = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: enabled
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors:
                            colors ??
                            const [Color(0xFF6FE8F5), Color(0xFF19AECB)],
                      )
                    : null,
                color: enabled ? null : AppColors.surfaceRaised,
              ),
            ),
          ),
          if (enabled)
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppDepth.topSheen),
              ),
            ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(borderRadius),
                  border: Border.all(
                    color: enabled
                        ? Colors.white.withValues(alpha: 0.24)
                        : AppColors.glassBorder,
                    width: 1,
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isLoading)
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: foreground,
                        ),
                      )
                    else if (icon != null)
                      Icon(icon, color: foreground, size: 18),
                    if (isLoading || icon != null)
                      const SizedBox(width: AppSpacing.xs),
                    Text(
                      label,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.1,
                      ),
                    ),
                    if (!isLoading && trailingIcon != null) ...[
                      const SizedBox(width: AppSpacing.xs),
                      Icon(trailingIcon, color: foreground, size: 18),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (!enabled) {
      return TactilePressable(
        enabled: false,
        semanticLabel: label,
        excludeSemantics: true,
        spec: TactileSpec.hero,
        child: Semantics(
          liveRegion: isLoading,
          child: SizedBox(
            width: expand ? double.infinity : null,
            height: height,
            child: face,
          ),
        ),
      );
    }

    return TactilePressable(
      onTap: onPressed,
      enabled: enabled,
      semanticLabel: label,
      excludeSemantics: true,
      spec: TactileSpec.hero,
      builder: (BuildContext context, double press) {
        // Lift the halo at rest; let it sink toward the surface on press.
        final double lift = 1.0 - press;
        final double blur = 18 * (0.55 + 0.45 * lift);
        final double offsetY = 3 + 5 * lift;
        return Semantics(
          liveRegion: isLoading,
          child: SizedBox(
            width: expand ? double.infinity : null,
            height: height,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(borderRadius),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.30 * (0.5 + 0.5 * lift)),
                    blurRadius: blur,
                    spreadRadius: -4,
                    offset: Offset(0, offsetY),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: 0.30 * (0.45 + 0.55 * lift),
                    ),
                    blurRadius: 12 * (0.5 + 0.5 * lift),
                    spreadRadius: -2,
                    offset: Offset(0, 1 + 4 * lift),
                  ),
                ],
              ),
              child: face,
            ),
          ),
        );
      },
    );
  }
}

/// Glass secondary button that sits on dark gradient cards.
class SquadSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool expand;
  final double height;
  final double borderRadius;

  const SquadSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.expand = true,
    this.height = 52,
    this.borderRadius = AppRadii.button,
  });

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && !isLoading;
    final Color foreground = enabled
        ? AppColors.textPrimary
        : AppColors.textMuted;

    final Widget face = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: enabled
                    ? AppColors.surfaceRaised.withValues(alpha: 0.70)
                    : AppColors.navySurface.withValues(alpha: 0.55),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0x17FFFFFF), Color(0x08FFFFFF)],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(borderRadius),
                  border: Border.all(
                    color: enabled
                        ? Colors.white.withValues(alpha: 0.14)
                        : Colors.white.withValues(alpha: 0.07),
                    width: 1,
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isLoading)
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: foreground,
                        ),
                      )
                    else if (icon != null)
                      Icon(icon, color: foreground, size: 18),
                    if (isLoading || icon != null)
                      const SizedBox(width: AppSpacing.xs),
                    Text(
                      label,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (!enabled) {
      return TactilePressable(
        enabled: false,
        semanticLabel: label,
        excludeSemantics: true,
        spec: TactileSpec.firm,
        child: Semantics(
          liveRegion: isLoading,
          child: SizedBox(
            width: expand ? double.infinity : null,
            height: height,
            child: face,
          ),
        ),
      );
    }

    return TactilePressable(
      onTap: onPressed,
      enabled: enabled,
      semanticLabel: label,
      excludeSemantics: true,
      spec: TactileSpec.firm,
      builder: (BuildContext context, double press) {
        final double lift = 1.0 - press;
        return Semantics(
          liveRegion: isLoading,
          child: SizedBox(
            width: expand ? double.infinity : null,
            height: height,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(borderRadius),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: 0.26 * (0.4 + 0.6 * lift),
                    ),
                    blurRadius: 12 * (0.45 + 0.55 * lift),
                    spreadRadius: -3,
                    offset: Offset(0, 1 + 4 * lift),
                  ),
                ],
              ),
              child: face,
            ),
          ),
        );
      },
    );
  }
}

/// Circular glass icon button with a 44px+ hit area, tactile press squish and
/// tooltip.
class SquadIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final Color? iconColor;
  final Color? background;
  final Color? borderColor;
  final String? tooltip;
  final String? semanticLabel;

  const SquadIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.size = 44,
    this.iconSize = 20,
    this.iconColor,
    this.background,
    this.borderColor,
    this.tooltip,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null;
    final Color border = borderColor ?? AppColors.glassBorder;

    Widget button = TactilePressable(
      onTap: enabled ? onPressed : null,
      enabled: enabled,
      semanticLabel: semanticLabel ?? tooltip,
      spec: TactileSpec.icon,
      builder: (BuildContext context, double press) {
        final double lift = 1.0 - press;
        return Opacity(
          opacity: enabled ? 1.0 : 0.45,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  background ?? AppColors.surfaceRaised.withValues(alpha: 0.78),
              border: Border.all(color: border, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: 0.24 * (0.35 + 0.65 * lift),
                  ),
                  blurRadius: 12 * (0.45 + 0.55 * lift),
                  spreadRadius: -2,
                  offset: Offset(0, 1 + 3 * lift),
                ),
              ],
            ),
            child: Center(
              child: Icon(
                icon,
                size: iconSize,
                color: iconColor ?? AppColors.textPrimary,
              ),
            ),
          ),
        );
      },
    );

    if (tooltip != null) {
      button = Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}
