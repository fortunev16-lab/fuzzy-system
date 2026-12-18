import 'package:flutter/material.dart';

import '../models/explore_promo.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'explore_morph.dart';
import 'explore_visuals.dart';
import 'pressable_scale.dart';

/// Small portrait card used in the horizontal Trending Now rail.
class ExploreTrendingCard extends StatelessWidget {
  final ExplorePromo promo;
  final double width;
  final GlobalKey? imageKey;
  final GlobalKey? titleKey;
  final ValueChanged<ExploreMorphSource> onOpen;

  const ExploreTrendingCard({
    super.key,
    required this.promo,
    required this.width,
    required this.onOpen,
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
    final BorderRadius radius = BorderRadius.circular(cornerRadius);

    return Semantics(
      button: true,
      label: 'Open ${promo.title}',
      child: SquadPressable(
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
        pressedScale: 0.97,
        semanticLabel: null,
        child: SizedBox(
          width: width,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.navySurface.withValues(alpha: 0.92),
              borderRadius: radius,
              border: Border.all(color: AppColors.glassBorder),
              boxShadow: AppElevation.level1,
            ),
            child: ClipRRect(
              borderRadius: radius,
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
          ),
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
class ExploreCategoryCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color accent;
  final int count;
  final VoidCallback onTap;

  const ExploreCategoryCard({
    super.key,
    required this.label,
    required this.icon,
    required this.accent,
    required this.count,
    required this.onTap,
  });

  static double heightFor(BuildContext context) {
    final TextScaler ts = MediaQuery.textScalerOf(context);
    final double textBlock = (ts.scale(13) * 1.3).ceilToDouble() +
        (ts.scale(10.5) * 1.35).ceilToDouble() +
        3;
    return (textBlock + 20).clamp(64.0, 110.0);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: false,
      label: '$label, $count ${count == 1 ? 'item' : 'items'}',
      child: SquadPressable(
        onTap: onTap,
        pressedScale: 0.97,
        semanticLabel: null,
        child: Container(
          width: 152,
          height: heightFor(context),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(AppColors.navySurface, accent, 0.18) ??
                    AppColors.navySurface,
                AppColors.navySurface.withValues(alpha: 0.92),
              ],
            ),
            border: Border.all(color: accent.withValues(alpha: 0.30)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: 0.26)),
                ),
                child: Icon(icon, color: accent, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: AppFonts.body,
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$count ${count == 1 ? 'item' : 'items'}',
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

    return Semantics(
      button: true,
      label: 'Open ${promo.title}',
      child: SquadPressable(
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
        pressedScale: 0.975,
        semanticLabel: null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: imageAspect,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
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
            const SizedBox(height: 8),
            Expanded(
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
          ],
        ),
      ),
    );
  }
}
