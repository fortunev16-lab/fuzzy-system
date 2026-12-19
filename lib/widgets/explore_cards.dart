import 'package:flutter/material.dart';

import '../models/explore_promo.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'explore_morph.dart';
import 'explore_visuals.dart';
import 'mosaic_tile.dart';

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

  static const double cornerRadius = 18;

  static const TextStyle titleStyle = TextStyle(
    fontFamily: AppFonts.body,
    color: AppColors.textPrimary,
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    height: 1.25,
  );

  @override
  Widget build(BuildContext context) {
    final ExploreCategoryStyle style = ExploreCategoryStyle.of(promo.category);

    return SizedBox(
      width: width,
      child: MosaicTile(
        padding: EdgeInsets.zero,
        borderRadius: cornerRadius,
        accent: style.accent,
        elevation: 1,
        rightSideOnly: true,
        mosaicOpacity: 0.5,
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
                                fontSize: 9.5,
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
                            ? '${styleName(promo.category)} spotlight'
                            : promo.description),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppFonts.body,
                      color: AppColors.textSecondary,
                      fontSize: 10.5,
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
    if (v.isEmpty) return 'Spotlight';
    return v[0].toUpperCase() + v.substring(1);
  }

  /// Height of the card for a given width, including its text block.
  static double heightFor(BuildContext context, double width) {
    final TextScaler ts = MediaQuery.textScalerOf(context);
    // Line boxes round up to whole pixels, so reserve the ceiling of each line.
    final double titleH = (ts.scale(12.5) * 1.25).ceilToDouble();
    final double subH = (ts.scale(10.5) * 1.3).ceilToDouble();
    return width + 18 + titleH + 3 + subH + 2;
  }
}

/// Category tile with live item count. Tapping it filters the page.
///
/// The icon, label and count are always centered vertically and horizontally
/// inside the tile, with fixed icon size, gap and single-line ellipsis text,
/// so every card balances at any width and text scale.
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

  static const double width = 104;
  static const double _iconBox = 22;
  static const double _iconGap = AppSpacing.xxs;
  static const double _lineGap = 1;
  static const double _verticalPad = AppSpacing.xs;
  static const double _horizontalPad = AppSpacing.xs;

  static double heightFor(BuildContext context) {
    final TextScaler ts = MediaQuery.textScalerOf(context);
    final double labelH = (ts.scale(11) * 1.25).ceilToDouble();
    final double countH = (ts.scale(9) * 1.3).ceilToDouble();
    final double content =
        _iconBox + _iconGap + labelH + _lineGap + countH + _verticalPad * 2;
    return content.clamp(58.0, 104.0);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: heightFor(context),
      child: MosaicTile(
        padding: const EdgeInsets.symmetric(
          horizontal: _horizontalPad,
          vertical: _verticalPad,
        ),
        borderRadius: 14,
        accent: accent,
        selected: selected,
        elevation: selected ? 2 : 1,
        rightSideOnly: true,
        mosaicOpacity: 0.55,
        onTap: onTap,
        semanticLabel: '$label, $count ${count == 1 ? 'item' : 'items'}',
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: _iconBox,
                height: _iconBox,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: selected ? 0.28 : 0.16),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: accent.withValues(alpha: selected ? 0.62 : 0.26),
                  ),
                ),
                child: Icon(
                  selected ? Icons.check_rounded : icon,
                  color: accent,
                  size: 13,
                ),
              ),
              const SizedBox(height: _iconGap),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: AppFonts.body,
                  color: AppColors.textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: _lineGap),
              Text(
                '$count ${count == 1 ? 'item' : 'items'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: AppFonts.body,
                  color: AppColors.textSecondary,
                  fontSize: 9,
                  fontWeight: FontWeight.w500,
                  height: 1.3,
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

  const ExploreGridCard({
    super.key,
    required this.promo,
    required this.onOpen,
    this.imageKey,
    this.titleKey,
  });

  static const double imageAspect = 1.3;
  static const double cornerRadius = 16;

  static const TextStyle titleStyle = TextStyle(
    fontFamily: AppFonts.body,
    color: AppColors.textPrimary,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );

  static double textBlockFor(BuildContext context) {
    final TextScaler ts = MediaQuery.textScalerOf(context);
    return 14 +
        (ts.scale(13) * 1.3).ceilToDouble() +
        2 +
        (ts.scale(10.5) * 1.32).ceilToDouble() +
        3;
  }

  @override
  Widget build(BuildContext context) {
    final ExploreCategoryStyle style = ExploreCategoryStyle.of(promo.category);
    final String badgeLabel =
        promo.isPromote ? 'PROMOTE' : promo.category.toUpperCase();
    final String subtitle = promo.isPromote
        ? 'Promote your project'
        : (promo.description.isEmpty
            ? '${ExploreTrendingCard.styleName(promo.category)} spotlight'
            : promo.description);

    return MosaicTile(
      padding: EdgeInsets.zero,
      borderRadius: cornerRadius,
      accent: style.accent,
      elevation: 1,
      rightSideOnly: true,
      mosaicOpacity: 0.45,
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
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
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
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: AppFonts.body,
                            color: AppColors.textSecondary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            height: 1.32,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: style.accent.withValues(alpha: 0.14),
                      border: Border.all(
                        color: style.accent.withValues(alpha: 0.24),
                      ),
                    ),
                    child: Icon(
                      Icons.arrow_outward_rounded,
                      color: style.accent,
                      size: 13,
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
