import 'package:flutter/material.dart';

import '../models/explore_promo.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'explore_morph.dart';
import 'explore_visuals.dart';
import 'glass_mosaic_texture.dart';
import 'mosaic_tile.dart';
import 'pressable_scale.dart';

/// Full-bleed featured spotlight banner: image backdrop, category badge,
/// title, short description and an Explore action. Supports paid spotlight
/// ranks (Rank 1, 2, 3) and unbooked slot states.
class ExploreSpotlightBanner extends StatelessWidget {
  final ExplorePromo promo;
  final bool dense;
  final int? rank;
  final bool isUnbooked;
  final VoidCallback? onTapUnbooked;
  final GlobalKey? imageKey;
  final GlobalKey? titleKey;
  final ValueChanged<ExploreMorphSource> onOpen;

  /// Optional badge and subtitle overrides. Used by the per-category top-rated
  /// carousel so it matches the Featured Spotlight banner in every other way.
  final String? badgeLabel;
  final String? subtitleOverride;

  const ExploreSpotlightBanner({
    super.key,
    required this.promo,
    required this.onOpen,
    this.dense = false,
    this.rank,
    this.isUnbooked = false,
    this.onTapUnbooked,
    this.imageKey,
    this.titleKey,
    this.badgeLabel,
    this.subtitleOverride,
  });

  static const double cornerRadius = 20;

  static const TextStyle titleStyle = TextStyle(
    fontFamily: AppFonts.display,
    color: AppColors.textPrimary,
    fontSize: 22,
    fontWeight: FontWeight.w800,
    height: 1.14,
    letterSpacing: -0.5,
  );

  @override
  Widget build(BuildContext context) {
    if (isUnbooked) {
      return _buildUnbookedCard(context);
    }

    final AppPalette palette = AppPaletteScope.of(context);
    final ExploreCategoryStyle style = ExploreCategoryStyle.of(
      promo.category,
      palette: palette,
    );
    final String badge = badgeLabel ?? _getBadgeLabel();
    final String subtitle = subtitleOverride ??
        (promo.isPromote
            ? 'Promote your project'
            : (rank != null
                ? 'Featured Spotlight #$rank'
                : '${_capitalize(promo.category)} spotlight'));

    return SquadPressable(
      onTap: () => onOpen(
        ExploreMorphSource.capture(
          context: context,
          promo: promo,
          imageKey: imageKey,
          titleKey: titleKey,
          titleStyle: titleStyle,
          cornerRadius: cornerRadius,
        ),
      ),
      pressedScale: 0.985,
      semanticLabel: 'Open ${promo.title}',
      excludeSemantics: true,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(cornerRadius),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
          boxShadow: AppElevation.level2,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(cornerRadius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              SizedBox(
                key: imageKey,
                child: ExploreImage(
                  src: promo.imageUrl,
                  fallbackAccent: style.accent,
                ),
              ),
              Positioned.fill(
                child: GlassMosaicOverlay(
                  rightSideOnly: true,
                  opacityMultiplier: 0.24,
                  primaryTint: style.accent,
                ),
              ),
              // Left-to-right shade so text stays readable on any image.
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Colors.black.withValues(alpha: 0.90),
                        Colors.black.withValues(alpha: 0.66),
                        Colors.black.withValues(alpha: 0.14),
                      ],
                      stops: const [0.0, 0.44, 1.0],
                    ),
                  ),
                ),
              ),
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.42),
                      ],
                      stops: const [0.55, 1.0],
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.all(dense ? 14 : 16),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final double maxTextWidth =
                          (constraints.maxWidth * (dense ? 0.62 : 0.74)).clamp(
                        180.0,
                        420.0,
                      );
                      return Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: maxTextWidth,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.46),
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.pill,
                                    ),
                                    border: Border.all(
                                      color: palette.accent.withValues(
                                        alpha: 0.55,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    badge,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: AppFonts.body,
                                      color: palette.accent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                ),
                                SizedBox(height: dense ? 6 : 8),
                                SizedBox(
                                  key: titleKey,
                                  child: Text(
                                    promo.title,
                                    maxLines: dense ? 1 : 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: titleStyle,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: AppFonts.body,
                                    color: style.accent,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (promo.description.trim().isNotEmpty) ...[
                                  SizedBox(height: dense ? 3 : 6),
                                  Text(
                                    promo.description,
                                    maxLines: dense ? 1 : 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: AppFonts.body,
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                      height: 1.38,
                                    ),
                                  ),
                                ],
                                SizedBox(height: dense ? 8 : 12),
                                // Visual only: the banner owns the tap.
                                IgnorePointer(
                                  child: Container(
                                    height: dense ? 34 : 38,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.34,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        AppRadii.pill,
                                      ),
                                      border: Border.all(
                                        color: palette.accent.withValues(
                                          alpha: 0.70,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Open',
                                          style: TextStyle(
                                            fontFamily: AppFonts.body,
                                            color: palette.accent,
                                            fontSize: dense ? 12 : 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Icon(
                                          Icons.arrow_forward_rounded,
                                          color: palette.accent,
                                          size: dense ? 14 : 15,
                                        ),
                                      ],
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
            ],
          ),
        ),
      ),
    );
  }

  String _getBadgeLabel() {
    if (rank == 1) return 'SPOTLIGHT #1 CHAMPION';
    if (rank == 2) return 'SPOTLIGHT #2 FEATURE';
    if (rank == 3) return 'SPOTLIGHT #3 FEATURE';
    if (promo.isPromote) return 'FEATURED';
    return promo.category.isEmpty ? 'FEATURED' : promo.category.toUpperCase();
  }

  Widget _buildUnbookedCard(BuildContext context) {
    final int r = rank ?? 1;
    final String badge = 'SPOTLIGHT #$r AVAILABLE';
    final String title = 'Claim Spotlight #$r 🚀';
    const String desc =
        'Feature your project at the top of Explore! Reach thousands of active members.';

    final AppPalette palette = AppPaletteScope.of(context);
    return MosaicTile(
      padding: const EdgeInsets.all(AppSpacing.md),
      borderRadius: cornerRadius,
      accent: palette.accent,
      elevation: 2,
      rightSideOnly: true,
      mosaicOpacity: 0.6,
      onTap: () => onTapUnbooked?.call(),
      semanticLabel: 'Book Spotlight Rank #$r',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: palette.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppRadii.pill),
              border: Border.all(
                color: palette.accent.withValues(alpha: 0.60),
              ),
            ),
            child: Text(
              badge,
              style: TextStyle(
                fontFamily: AppFonts.body,
                color: palette.accent,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ),
          SizedBox(height: dense ? 6 : 8),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: titleStyle,
          ),
          const SizedBox(height: 4),
          const Text(
            desc,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppFonts.body,
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          SizedBox(height: dense ? 8 : 12),
          Container(
            height: dense ? 34 : 38,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(palette.accent, Colors.white, 0.25)!,
                  palette.glowTop,
                ],
              ),
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Book Now',
                  style: TextStyle(
                    fontFamily: AppFonts.body,
                    color: AppColors.onAccent,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(width: 6),
                Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.onAccent,
                  size: 15,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _capitalize(String value) {
    final String v = value.trim();
    if (v.isEmpty) return 'Spotlight';
    return v[0].toUpperCase() + v.substring(1);
  }
}

/// Free promotions contact card shown at the bottom of Explore. It follows the
/// same layout as the unbooked paid spotlight card, but there is no payment:
/// the tap opens an email to the My Squad team.
class ExplorePromoContactCard extends StatelessWidget {
  static const String contactEmail = 'my.squad.global@gmail.com';

  final VoidCallback? onContact;

  const ExplorePromoContactCard({super.key, this.onContact});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPaletteScope.of(context);
    return MosaicTile(
      padding: const EdgeInsets.all(AppSpacing.md),
      borderRadius: ExploreSpotlightBanner.cornerRadius,
      accent: palette.accent,
      elevation: 2,
      rightSideOnly: true,
      mosaicOpacity: 0.6,
      onTap: () => onContact?.call(),
      semanticLabel: 'Contact us for free promotions',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: palette.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppRadii.pill),
              border: Border.all(
                color: palette.accent.withValues(alpha: 0.60),
              ),
            ),
            child: Text(
              'FREE PROMOTIONS',
              style: TextStyle(
                fontFamily: AppFonts.body,
                color: palette.accent,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Promote with no fee',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ExploreSpotlightBanner.titleStyle,
          ),
          const SizedBox(height: 4),
          const Text(
            'Have a promo to share? Message our team and we post it on Explore for free.',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppFonts.body,
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 6),
          const Row(
            children: [
              Icon(
                Icons.mail_outline_rounded,
                color: AppColors.textSecondary,
                size: 14,
              ),
              SizedBox(width: 5),
              Expanded(
                child: Text(
                  contactEmail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppFonts.body,
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Contact us',
                  style: TextStyle(
                    fontFamily: AppFonts.body,
                    color: AppColors.onAccent,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(width: 6),
                Icon(Icons.mail_rounded, color: AppColors.onAccent, size: 15),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
