import 'package:flutter/material.dart';

import '../models/explore_promo.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'explore_morph.dart';
import 'explore_visuals.dart';
import 'mosaic_tile.dart';
import 'tactile.dart';

/// Small portrait card used in the horizontal Trending Now rail.
class ExploreTrendingCard extends StatelessWidget {
  final ExplorePromo promo;
  final double width;
  final double? rating;
  final GlobalKey? imageKey;
  final GlobalKey? titleKey;
  final ValueChanged<ExploreMorphSource> onOpen;

  const ExploreTrendingCard({
    super.key,
    required this.promo,
    required this.width,
    required this.onOpen,
    this.rating,
    this.imageKey,
    this.titleKey,
  });

  static const double cornerRadius = 16;

  static const TextStyle titleStyle = TextStyle(
    fontFamily: AppFonts.body,
    color: AppColors.textPrimary,
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    height: 1.25,
  );

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPaletteScope.of(context);
    final ExploreCategoryStyle style = ExploreCategoryStyle.of(
      promo.category,
      palette: palette,
    );

    return SizedBox(
      width: width,
      child: MosaicTile(
        padding: EdgeInsets.zero,
        borderRadius: cornerRadius,
        accent: style.accent,
        elevation: 1,
        rightSideOnly: true,
        mosaicOpacity: 0.28,
        semanticLabel: 'Open ${promo.title}',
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: 1.0,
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
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.30),
                          ],
                          stops: const [0.6, 1.0],
                        ),
                      ),
                    ),
                  ),
                  if (rating != null && rating! > 0)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          border: Border.all(
                            color: AppColors.goldAccent.withValues(alpha: 0.5),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              color: AppColors.goldAccent,
                              size: 11,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              rating!.toStringAsFixed(1),
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    key: titleKey,
                    child: Text(
                      promo.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    promo.isPromote
                        ? 'Promote your project'
                        : (promo.description.isEmpty
                            ? '${styleName(promo.category)} listing'
                            : promo.description),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppFonts.body,
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String styleName(String category) {
    final String v = category.trim();
    if (v.isEmpty) return 'Project';
    return v[0].toUpperCase() + v.substring(1);
  }

  /// Height of the card for a given width, including its text block.
  static double heightFor(BuildContext context, double width) {
    final TextScaler ts = MediaQuery.textScalerOf(context);
    // Line boxes round up to whole pixels, so reserve the ceiling of each line.
    final double titleH = (ts.scale(12.5) * 1.25).ceilToDouble();
    final double subH = (ts.scale(11) * 1.3).ceilToDouble();
    return width + 18 + titleH + 3 + subH + 2;
  }
}

/// Compact category chip with live item count. Tapping it filters the page.
/// Chips are lighter to scan than large cards and fit more on small screens.
class ExploreCategoryCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color accent;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const ExploreCategoryCard({
    super.key,
    required this.label,
    required this.icon,
    required this.accent,
    required this.count,
    required this.onTap,
    this.selected = false,
  });

  static double heightFor(BuildContext context) {
    final TextScaler ts = MediaQuery.textScalerOf(context);
    final double textH = (ts.scale(13) * 1.25).ceilToDouble();
    return (textH + 22).clamp(44.0, 58.0);
  }

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);
    return SizedBox(
      height: heightFor(context),
      child: AnimatedScale(
        scale: selected ? 1.045 : 1.0,
        duration: reduce ? Duration.zero : AppMotion.fast,
        curve: AppMotion.easeOut,
        child: MosaicTile(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          borderRadius: AppRadii.pill,
          accent: accent,
          baseColor:
              selected ? Color.lerp(AppColors.navySurface, accent, 0.22) : null,
          selected: selected,
          elevation: selected ? 2 : 1,
          rightSideOnly: true,
          mosaicOpacity: 0.4,
          onTap: onTap,
          semanticLabel:
              '$label, $count ${count == 1 ? 'listing' : 'listings'}${selected ? ', selected' : ''}',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? Icons.check_rounded : icon,
                color: accent,
                size: 16,
              ),
              const SizedBox(width: 7),
              Text(
                label,
                maxLines: 1,
                style: const TextStyle(
                  fontFamily: AppFonts.body,
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: selected ? 0.32 : 0.12),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontFamily: AppFonts.body,
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    fontFeatures: const [FontFeature.tabularFigures()],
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

/// Image-first grid tile used in New & Noteworthy.
class ExploreGridCard extends StatelessWidget {
  final ExplorePromo promo;
  final GlobalKey? imageKey;
  final GlobalKey? titleKey;
  final ValueChanged<ExploreMorphSource> onOpen;
  final double? rating;
  final bool saved;
  final VoidCallback? onToggleSave;

  const ExploreGridCard({
    super.key,
    required this.promo,
    required this.onOpen,
    this.imageKey,
    this.titleKey,
    this.rating,
    this.saved = false,
    this.onToggleSave,
  });

  static const double imageAspect = 1.3;
  static const double cornerRadius = 16;

  static const TextStyle titleStyle = TextStyle(
    fontFamily: AppFonts.body,
    color: AppColors.textPrimary,
    fontSize: 13.5,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );

  static double textBlockFor(BuildContext context) {
    final TextScaler ts = MediaQuery.textScalerOf(context);
    return 14 +
        (ts.scale(13.5) * 1.3).ceilToDouble() +
        2 +
        (ts.scale(11.5) * 1.32).ceilToDouble() * 2 +
        3;
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPaletteScope.of(context);
    final ExploreCategoryStyle style = ExploreCategoryStyle.of(
      promo.category,
      palette: palette,
    );
    final String badgeLabel =
        promo.isPromote ? 'PROMOTE' : promo.category.toUpperCase();
    final String subtitle = promo.isPromote
        ? 'Promote your project'
        : (promo.description.isEmpty
            ? '${ExploreTrendingCard.styleName(promo.category)} listing'
            : promo.description);

    return MosaicTile(
      padding: EdgeInsets.zero,
      borderRadius: cornerRadius,
      accent: style.accent,
      elevation: 1,
      rightSideOnly: true,
      mosaicOpacity: 0.28,
      semanticLabel: 'Open ${promo.title}',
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: imageAspect,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(cornerRadius),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SizedBox.expand(
                    key: imageKey,
                    child: ExploreImage(
                      src: promo.imageUrl,
                      fallbackAccent: style.accent,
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
                          stops: const [0.5, 1.0],
                        ),
                      ),
                    ),
                  ),
                  if (badgeLabel.isNotEmpty)
                    Positioned(
                      left: 8,
                      top: 8,
                      right: 8,
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: ExploreCategoryBadge(
                          label: badgeLabel,
                          accent: style.accent,
                        ),
                      ),
                    ),
                  if (rating != null && rating! > 0)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          border: Border.all(
                            color: AppColors.goldAccent.withValues(alpha: 0.5),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              color: AppColors.goldAccent,
                              size: 11,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              rating!.toStringAsFixed(1),
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (onToggleSave != null)
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: Semantics(
                        button: true,
                        label: saved
                            ? 'Remove ${promo.title} from saved'
                            : 'Save ${promo.title}',
                        excludeSemantics: true,
                        child: TactilePressable(
                          onTap: onToggleSave,
                          spec: TactileSpec.soft,
                          provideSemantics: false,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.black.withValues(
                                alpha: saved ? 0.62 : 0.48,
                              ),
                              border: Border.all(
                                color: style.accent.withValues(
                                  alpha: saved ? 0.80 : 0.45,
                                ),
                              ),
                            ),
                            child: Icon(
                              saved
                                  ? Icons.bookmark_rounded
                                  : Icons.bookmark_border_rounded,
                              color: saved
                                  ? style.accent
                                  : AppColors.textPrimary,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    key: titleKey,
                    child: Text(
                      promo.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppFonts.body,
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      height: 1.32,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
