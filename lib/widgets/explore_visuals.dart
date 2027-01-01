import 'dart:convert';

import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'skeleton.dart';
import 'tactile.dart';

/// Visual identity for one spotlight category: icon and accent colour.
/// Used by category cards, badges and section accents. The style depends only
/// on the category text from Firebase, so new categories work automatically.
class ExploreCategoryStyle {
  final IconData icon;
  final Color accent;

  const ExploreCategoryStyle({required this.icon, required this.accent});

  static ExploreCategoryStyle of(String category, {AppPalette? palette}) {
    final AppPalette p = palette ?? AppPaletteController.instance.value;
    final Color accent = p.accent;
    switch (category.toLowerCase().trim()) {
      case 'music':
        return ExploreCategoryStyle(
          icon: Icons.music_note_rounded,
          accent: Color.lerp(p.glowBottom, accent, 0.4)!,
        );
      case 'game':
      case 'games':
      case 'gaming':
        return ExploreCategoryStyle(
          icon: Icons.sports_esports_rounded,
          accent: Color.lerp(p.glowTop, accent, 0.35)!,
        );
      case 'app':
      case 'apps':
        return ExploreCategoryStyle(
          icon: Icons.grid_view_rounded,
          accent: accent,
        );
      case 'project':
      case 'projects':
      case 'shop':
      case 'shops':
        return ExploreCategoryStyle(
          icon: Icons.bolt_rounded,
          accent: Color.lerp(accent, Colors.white, 0.24)!,
        );
      case 'art':
        return ExploreCategoryStyle(
          icon: Icons.palette_rounded,
          accent: Color.lerp(p.glowBottom, Colors.white, 0.22)!,
        );
      case 'promote':
        return ExploreCategoryStyle(
          icon: Icons.campaign_rounded,
          accent: Color.lerp(accent, Colors.white, 0.36)!,
        );
      default:
        return ExploreCategoryStyle(
          icon: Icons.category_rounded,
          accent: accent,
        );
    }
  }
}

/// Bottom fade laid over Explore hero images. Shared by cards, the flying
/// morph image and the full-screen detail header so they match seamlessly.
const LinearGradient exploreImageFade = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0x00000000), Color(0x8C000000)],
  stops: [0.55, 1.0],
);

/// Section header with a small accent bar, title and optional trailing text.
class ExploreSectionHeader extends StatelessWidget {
  final String title;
  final String? trailing;
  final VoidCallback? onTrailingTap;

  const ExploreSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.onTrailingTap,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Widget trailingWidget = trailing == null
        ? const SizedBox.shrink()
        : (onTrailingTap != null
            ? SquadTextTrailing(label: trailing!, onTap: onTrailingTap!)
            : Text(
                trailing!,
                maxLines: 1,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
              ));

    return Row(
      children: [
        Container(
          width: 3,
          height: 16,
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleLarge?.copyWith(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: AppSpacing.xs),
          trailingWidget,
        ],
      ],
    );
  }
}

/// Small text action shown at the right of a section header.
class SquadTextTrailing extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const SquadTextTrailing({
    super.key,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactilePressable(
      onTap: onTap,
      spec: TactileSpec.subtle,
      semanticLabel: label,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: AppFonts.body,
                color: AppColors.cyanAccent,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.chevron_right_rounded,
              color: AppColors.cyanAccent,
              size: 15,
            ),
          ],
        ),
      ),
    );
  }
}

/// Category pill shown on the top-left corner of an image tile.
class ExploreCategoryBadge extends StatelessWidget {
  final String label;
  final Color accent;

  const ExploreCategoryBadge({
    super.key,
    required this.label,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.52),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: accent.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: AppFonts.body,
          color: accent,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
        ),
      ),
    );
  }
}

/// Network, memory or fallback image for Explore surfaces.
class ExploreImage extends StatelessWidget {
  final String src;
  final Color? fallbackAccent;

  const ExploreImage({super.key, required this.src, this.fallbackAccent});

  @override
  Widget build(BuildContext context) {
    final Color accent = fallbackAccent ?? AppColors.cyanAccent;
    final Widget fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(AppColors.surfaceRaised, accent, 0.16) ??
                AppColors.surfaceRaised,
            AppColors.navySurface,
          ],
        ),
      ),
      child: Center(child: Icon(Icons.image_rounded, color: accent, size: 26)),
    );

    if (src.isEmpty) return fallback;

    if (src.startsWith('data:image')) {
      try {
        final int comma = src.indexOf(',');
        if (comma != -1) {
          return Image.memory(
            base64Decode(src.substring(comma + 1)),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, __, ___) => fallback,
          );
        }
      } catch (_) {
        return fallback;
      }
      return fallback;
    }

    return Image.network(
      src,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      frameBuilder: (context, child, frame, wasSync) {
        if (wasSync) return child;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (frame == null)
              SquadSkeleton(
                color: AppColors.surfaceRaised,
                borderRadius: 0,
              ),
            AnimatedOpacity(
              opacity: frame == null ? 0.0 : 1.0,
              duration: AppMotion.duration(context, AppMotion.medium),
              curve: AppMotion.easeOut,
              child: child,
            ),
          ],
        );
      },
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}
