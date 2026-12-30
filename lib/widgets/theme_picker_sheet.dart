import 'package:flutter/material.dart';

import '../services/app_sounds.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import '../utils/app_haptics.dart';
import 'mosaic_tile.dart';
import 'squad_sheet.dart';
import 'tactile.dart';

/// Opens the app theme picker. A tap applies the palette at once and saves it
/// on the device.
Future<void> showThemePickerSheet(BuildContext context) {
  return showSquadSheet<void>(
    context: context,
    builder: (_) => const ThemePickerSheet(),
  );
}

class ThemePickerSheet extends StatelessWidget {
  const ThemePickerSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final AppPalette active = AppPaletteScope.of(context);
    final TextTheme textTheme = Theme.of(context).textTheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.82,
          ),
          child: MosaicTile(
            borderRadius: AppRadii.sheet,
            accent: AppColors.cyanAccent,
            baseColor: AppColors.cardSurface,
            elevation: 3,
            mosaicOpacity: 0.45,
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 10),
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'APPEARANCE',
                            style: textTheme.labelMedium?.copyWith(
                              color: AppColors.cyanAccent,
                              fontSize: 10.5,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'App theme',
                            style: textTheme.titleLarge?.copyWith(fontSize: 20),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.textSecondary,
                        size: 22,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Pick a palette. It changes the whole app and stays saved.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    height: 1.42,
                  ),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 4),
                    child: LayoutBuilder(
                      builder:
                          (BuildContext context, BoxConstraints constraints) {
                            const double gap = 10;
                            final double tileWidth =
                                (constraints.maxWidth - gap) / 2;
                            return Wrap(
                              spacing: gap,
                              runSpacing: gap,
                              children: [
                                for (final AppPalette palette
                                    in AppPalette.all)
                                  SizedBox(
                                    width: tileWidth,
                                    child: _PaletteTile(
                                      palette: palette,
                                      selected: palette.id == active.id,
                                      onTap: () {
                                        AppHaptics.success();
                                        AppSounds.cue(AppSound.pop);
                                        AppPaletteController.instance.select(
                                          palette,
                                        );
                                      },
                                    ),
                                  ),
                              ],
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
}

class _PaletteTile extends StatelessWidget {
  final AppPalette palette;
  final bool selected;
  final VoidCallback onTap;

  const _PaletteTile({
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);
    return TactilePressable(
      onTap: onTap,
      spec: TactileSpec.soft,
      selected: selected,
      semanticLabel: '${palette.label} theme${selected ? ', selected' : ''}',
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: reduce ? Duration.zero : AppMotion.fast,
        curve: AppMotion.easeOut,
        height: 96,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.cardSmall),
          border: Border.all(
            color: selected
                ? palette.accent
                : Colors.white.withValues(alpha: 0.10),
            width: selected ? 1.6 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: palette.accent.withValues(alpha: 0.24),
                    blurRadius: 16,
                    spreadRadius: -4,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Wallpaper preview, with the card gradient as a quiet fallback.
            Image.network(
              palette.bgThumbUrl,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: palette.background,
                  ),
                ),
              ),
            ),
            // Dark floor so the label stays readable over the artwork.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.04),
                    Colors.black.withValues(alpha: 0.66),
                  ],
                  stops: const [0.3, 1.0],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _dot(palette.accent),
                      const SizedBox(width: 4),
                      _dot(palette.glowTop),
                      const SizedBox(width: 4),
                      _dot(palette.glowBottom),
                      const Spacer(),
                      if (selected)
                        Icon(
                          Icons.check_circle_rounded,
                          color: palette.accent,
                          size: 18,
                        ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    palette.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.handleText,
                      fontFamily: AppFonts.display,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      shadows: const [
                        Shadow(
                          color: Color(0xA0000000),
                          blurRadius: 6,
                          offset: Offset(0, 1),
                        ),
                      ],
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

  Widget _dot(Color color) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
    );
  }
}
