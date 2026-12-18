import 'package:flutter/material.dart';

import '../models/explore_promo.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'explore_morph.dart';
import 'explore_visuals.dart';
import 'pressable_scale.dart';

/// Full-bleed featured spotlight banner: image backdrop, category badge,
/// title, short description and an Explore action. The whole banner is one
/// tap target and opens the full spotlight sheet, where likes, comments,
/// star ratings, share and the action link live.
class ExploreSpotlightBanner extends StatelessWidget {
  final ExplorePromo promo;
  final bool dense;
  final GlobalKey? imageKey;
  final GlobalKey? titleKey;
  final ValueChanged<ExploreMorphSource> onOpen;

  const ExploreSpotlightBanner({
    super.key,
    required this.promo,
    required this.onOpen,
    this.dense = false,
    this.imageKey,
    this.titleKey,
  });

  static const double cornerRadius = 24;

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
    final ExploreCategoryStyle style = ExploreCategoryStyle.of(promo.category);
    final String badgeLabel = promo.isPromote
        ? 'FEATURED'
        : (promo.category.isEmpty ? 'FEATURED' : promo.category.toUpperCase());
    final String subtitle = promo.isPromote
        ? 'Promote your project'
        : '${_capitalize(promo.category)} spotlight';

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
        pressedScale: 0.985,
        semanticLabel: null,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
            boxShadow: AppElevation.level2,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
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
                            (constraints.maxWidth * (dense ? 0.62 : 0.74))
                                .clamp(180.0, 420.0);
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
                                      color:
                                          Colors.black.withValues(alpha: 0.46),
                                      borderRadius:
                                          BorderRadius.circular(AppRadii.pill),
                                      border: Border.all(
                                        color: AppColors.cyanAccent
                                            .withValues(alpha: 0.55),
                                      ),
                                    ),
                                    child: Text(
                                      badgeLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: AppFonts.body,
                                        color: AppColors.cyanAccent,
                                        fontSize: 9,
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
                                        color: Colors.black
                                            .withValues(alpha: 0.34),
                                        borderRadius: BorderRadius.circular(
                                            AppRadii.pill),
                                        border: Border.all(
                                          color: AppColors.cyanAccent
                                              .withValues(alpha: 0.70),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Explore',
                                            style: TextStyle(
                                              fontFamily: AppFonts.body,
                                              color: AppColors.cyanAccent,
                                              fontSize: dense ? 12 : 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Icon(
                                            Icons.arrow_forward_rounded,
                                            color: AppColors.cyanAccent,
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
      ),
    );
  }

  static String _capitalize(String value) {
    final String v = value.trim();
    if (v.isEmpty) return 'Spotlight';
    return v[0].toUpperCase() + v.substring(1);
  }
}
