import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'mosaic_tile.dart';

/// Compact vertical action tile used in bento rows and grids.
///
/// Sits on the same mosaic surface as every card: icon badge on top, then an
/// optional eyebrow, a short title and a quiet subtitle. Two tiles of the same
/// row stretch to the same height.
class BentoActionTile extends StatelessWidget {
  final IconData icon;
  final Color accent;

  /// Text and icon colour. Defaults to [accent].
  final Color? accentText;

  /// Second colour for the gradient icon badge when [gradientIcon] is true.
  final Color? gradientEnd;
  final bool gradientIcon;

  final String? eyebrow;
  final String title;
  final String subtitle;
  final double titleSize;

  final int mosaicVariant;
  final double mosaicOpacity;
  final Color? baseColor;

  final VoidCallback? onTap;
  final String semanticLabel;
  final Widget? trailing;
  final Widget? footer;

  const BentoActionTile({
    super.key,
    required this.icon,
    required this.accent,
    this.accentText,
    this.gradientEnd,
    this.gradientIcon = false,
    this.eyebrow,
    required this.title,
    required this.subtitle,
    this.titleSize = 15.5,
    this.mosaicVariant = 0,
    this.mosaicOpacity = 0.42,
    this.baseColor,
    this.onTap,
    required this.semanticLabel,
    this.trailing,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color textAccent = accentText ?? accent;
    final bool hasEyebrow = eyebrow != null && eyebrow!.isNotEmpty;

    return MosaicTile(
      borderRadius: AppRadii.card,
      elevation: 1,
      accent: accent,
      baseColor: baseColor,
      mosaicVariant: mosaicVariant,
      mosaicOpacity: mosaicOpacity,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: gradientIcon
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.lerp(accent, Colors.white, 0.22)!,
                            gradientEnd ?? accent,
                          ],
                        )
                      : null,
                  color: gradientIcon
                      ? null
                      : accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: gradientIcon
                      ? null
                      : Border.all(
                          color: accent.withValues(alpha: 0.28),
                        ),
                  boxShadow: gradientIcon
                      ? [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.26),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Icon(
                    icon,
                    color: gradientIcon ? AppColors.onAccent : textAccent,
                    size: 19,
                  ),
                ),
              ),
              const Spacer(),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 12),
          if (hasEyebrow) ...[
            Text(
              eyebrow!.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textAccent,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 3),
          ],
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleMedium?.copyWith(
              fontSize: titleSize,
              height: 1.18,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
              fontSize: 11.5,
              height: 1.36,
            ),
          ),
          if (footer != null) ...[
            const SizedBox(height: 10),
            footer!,
          ],
        ],
      ),
    );
  }
}

/// Small round arrow badge that sits in the top-right of a bento tile.
class BentoArrowBadge extends StatelessWidget {
  final Color accent;
  final Color? iconColor;
  final IconData icon;

  const BentoArrowBadge({
    super.key,
    required this.accent,
    this.iconColor,
    this.icon = Icons.chevron_right_rounded,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        shape: BoxShape.circle,
        border: Border.all(color: accent.withValues(alpha: 0.24)),
      ),
      child: Center(
        child: Icon(
          icon,
          color: iconColor ?? accent,
          size: 16,
        ),
      ),
    );
  }
}
