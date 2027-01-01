import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/pulse_analytics_service.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import '../utils/display_text.dart';
import 'champion_spotlight_dialog.dart';
import 'glass_mosaic_texture.dart';
import 'mosaic_tile.dart';
import 'skeleton.dart';
import 'squad_button.dart';
import 'squad_sheet.dart';

enum _ProjectLinkType { music, app, social, web }

_ProjectLinkType _parseLinkType(String? raw) {
  switch ((raw ?? '').toLowerCase()) {
    case 'music':
    case 'spotify':
      return _ProjectLinkType.music;
    case 'app':
    case 'play':
    case 'playstore':
      return _ProjectLinkType.app;
    case 'social':
    case 'instagram':
    case 'ig':
      return _ProjectLinkType.social;
    default:
      return _ProjectLinkType.web;
  }
}

class _RankPalette {
  final Color gradientStart;
  final Color gradientEnd;
  final Color borderColor;
  final Color rankTextColor;
  final Color glowColor;
  final GlassMosaicTheme mosaicTheme;

  const _RankPalette({
    required this.gradientStart,
    required this.gradientEnd,
    required this.borderColor,
    required this.rankTextColor,
    required this.glowColor,
    required this.mosaicTheme,
  });
}

const _RankPalette _palette1 = _RankPalette(
  gradientStart: Color(0xFF4A3A0C),
  gradientEnd: Color(0xFF12161C),
  borderColor: Color(0xFFD9A441),
  rankTextColor: Color(0xFFF7C873),
  glowColor: Color(0xFFF59E0B),
  mosaicTheme: GlassMosaicTheme.goldAmber,
);

const _RankPalette _palette2 = _RankPalette(
  gradientStart: Color(0xFF28394B),
  gradientEnd: Color(0xFF0E1724),
  borderColor: Color(0xFF8FA3BF),
  rankTextColor: Color(0xFFD6E0EE),
  glowColor: Color(0xFF64748B),
  mosaicTheme: GlassMosaicTheme.deepBlue,
);

const _RankPalette _palette3 = _RankPalette(
  gradientStart: Color(0xFF43301E),
  gradientEnd: Color(0xFF121620),
  borderColor: Color(0xFFC9854A),
  rankTextColor: Color(0xFFF0AE6E),
  glowColor: Color(0xFFEA580C),
  mosaicTheme: GlassMosaicTheme.goldAmber,
);

_RankPalette _paletteFor(int rank, AppPalette theme) {
  final _RankPalette base =
      rank == 1 ? _palette1 : (rank == 2 ? _palette2 : _palette3);
  return _RankPalette(
    gradientStart: Color.lerp(base.gradientStart, theme.background[0], 0.45)!,
    gradientEnd: Color.lerp(base.gradientEnd, theme.background[2], 0.55)!,
    borderColor: Color.lerp(base.borderColor, theme.accent, 0.4)!,
    rankTextColor: Color.lerp(base.rankTextColor, theme.accent, 0.35)!,
    glowColor: theme.glowTop,
    mosaicTheme: base.mosaicTheme,
  );
}

class HomeSpotlightCard extends StatefulWidget {
  const HomeSpotlightCard({super.key});

  @override
  State<HomeSpotlightCard> createState() => _HomeSpotlightCardState();
}

class _HomeSpotlightCardState extends State<HomeSpotlightCard>
    with AutomaticKeepAliveClientMixin {
  late Stream<DatabaseEvent> _spotlightStream;
  late final PageController _pageController;
  int _currentPage = 0;

  static Map<int, Map<String, dynamic>>? _cachedSpotlights;
  static bool _hasLoadedOnce = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.88);
    _spotlightStream = PulseAnalyticsService().getTop3SpotlightsStream();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  String _getCountryFlag(String code) {
    final clean = code.toUpperCase().trim();
    if (clean.length != 2 || clean == 'XX') return '🌍';
    final int firstLetter = clean.codeUnitAt(0) - 0x41 + 0x1F1E6;
    final int secondLetter = clean.codeUnitAt(1) - 0x41 + 0x1F1E6;
    return String.fromCharCode(firstLetter) + String.fromCharCode(secondLetter);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final AppPalette theme = AppPaletteScope.of(context);
    return StreamBuilder<DatabaseEvent>(
      stream: _spotlightStream,
      builder: (context, snapshot) {
        final Map<int, Map<String, dynamic>> rankSpotlights = {};
        final int now = DateTime.now().millisecondsSinceEpoch;

        if (snapshot.hasData && snapshot.data?.snapshot.value != null) {
          try {
            final raw = snapshot.data!.snapshot.value;
            if (raw is Map) {
              final rootMap = Map<String, dynamic>.from(raw);

              for (int r = 1; r <= 3; r++) {
                final key = 'rank_$r';
                if (rootMap.containsKey(key) && rootMap[key] is Map) {
                  final item = Map<String, dynamic>.from(rootMap[key] as Map);
                  if (PulseAnalyticsService.isSpotlightActive(
                    item,
                    nowMs: now,
                  )) {
                    rankSpotlights[r] = item;
                  }
                }
              }
            }
          } catch (_) {}

          _cachedSpotlights = Map.from(rankSpotlights);
          _hasLoadedOnce = true;
        }

        final bool isWaitingWithoutCache =
            snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData &&
                !_hasLoadedOnce;
        final Map<int, Map<String, dynamic>> effectiveSpotlights =
            snapshot.hasData ? rankSpotlights : (_cachedSpotlights ?? {});

        final List<int> bookedRanks = <int>[
          for (int r = 1; r <= 3; r++)
            if (effectiveSpotlights[r] != null) r,
        ];
        final List<int> openRanks = <int>[
          for (int r = 1; r <= 3; r++)
            if (effectiveSpotlights[r] == null) r,
        ];

        if (isWaitingWithoutCache) {
          return SizedBox(height: 236, child: _buildLoadingSkeletonCard(1));
        }

        // Never show empty paid slots on the Hub. If no slot is booked today,
        // show one quiet link to book a slot instead of a sales card.
        if (bookedRanks.isEmpty) return _buildFeatureLink(openRanks: openRanks);

        final int current = _currentPage.clamp(0, bookedRanks.length - 1);
        // The card grows with large system text so its content never
        // overflows the fixed base height.
        final double textScale = MediaQuery.textScalerOf(
          context,
        ).scale(1.0).clamp(1.0, 1.3);
        final double cardHeight = 236 + (textScale - 1) * 200;
        return _fadeIn(Column(
          children: [
            SizedBox(
              height: cardHeight,
              child: PageView.builder(
                controller: _pageController,
                itemCount: bookedRanks.length,
                onPageChanged: (index) => setState(() => _currentPage = index),
                itemBuilder: (context, index) {
                  final int rank = bookedRanks[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: ChampionSpotlightCard(
                      rank: rank,
                      data: effectiveSpotlights[rank],
                      countryFlagBuilder: _getCountryFlag,
                    ),
                  );
                },
              ),
            ),
            if (bookedRanks.length > 1) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(bookedRanks.length, (index) {
                  final bool isActive = current == index;
                  final _RankPalette palette = _paletteFor(
                    bookedRanks[index],
                    theme,
                  );
                  return AnimatedContainer(
                    duration: AppMotion.reduceMotion(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 260),
                    curve: Curves.easeOut,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: isActive ? 22 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: isActive
                          ? palette.rankTextColor
                          : Colors.white.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  );
                }),
              ),
            ],
            const SizedBox(height: 10),
            // A booked spot never hides the booking link for the open spots.
            _buildFeatureLink(openRanks: openRanks),
          ],
        ));
      },
    );
  }

  /// Gentle fade-in when the booked spotlight replaces its skeleton.
  Widget _fadeIn(Widget child) {
    final bool reduce = AppMotion.reduceMotion(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: reduce ? 1.0 : 0.0, end: 1.0),
      duration: reduce ? Duration.zero : AppMotion.medium,
      curve: AppMotion.easeOut,
      builder: (BuildContext context, double value, Widget? child) =>
          Opacity(opacity: value, child: child),
      child: child,
    );
  }

  Widget _buildFeatureLink({List<int> openRanks = const <int>[1, 2, 3]}) {
    final bool anyOpen = openRanks.isNotEmpty;
    final String title;
    final String subtitle;
    if (!anyOpen) {
      title = 'All 3 spotlight spots are booked today';
      subtitle = 'New spots open every day.';
    } else if (openRanks.length == 1) {
      title = 'Spotlight #${openRanks.first} is open';
      subtitle = 'Feature your project on the Hub for 24 hours.';
    } else if (openRanks.length == 3) {
      title = 'No spotlight is booked today';
      subtitle = 'Feature your project on the Hub for 24 hours.';
    } else {
      title = 'Spotlights #${openRanks[0]} & #${openRanks[1]} are open';
      subtitle = 'Feature your project on the Hub for 24 hours.';
    }

    return MosaicTile(
      borderRadius: AppRadii.card,
      elevation: 1,
      accent: AppColors.goldAccent,
      mosaicVariant: 1,
      mosaicOpacity: 0.32,
      rightSideOnly: true,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.goldAccent.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: AppColors.goldAccent.withValues(alpha: 0.26),
              ),
            ),
            child: Icon(
              anyOpen
                  ? Icons.workspace_premium_rounded
                  : Icons.hourglass_bottom_rounded,
              color: AppColors.goldAccent,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontFamily: AppFonts.display,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.8,
                    height: 1.34,
                  ),
                ),
              ],
            ),
          ),
          if (anyOpen) ...[
            const SizedBox(width: 4),
            TextButton(
              onPressed: () {
                showSquadDialog<void>(
                  context: context,
                  builder: (_) =>
                      ChampionSpotlightDialog(initialRank: openRanks.first),
                );
              },
              child: const Text('Feature'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoadingSkeletonCard(int rank) {
    final _RankPalette palette = _paletteFor(
      rank,
      AppPaletteScope.of(context),
    );

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.gradientStart, palette.gradientEnd],
        ),
        borderRadius: BorderRadius.circular(AppRadii.hero),
        border: Border.all(
          color: palette.borderColor.withValues(alpha: 0.24),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.hero),
        child: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppDepth.topSheen),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.rankTextColor.withValues(alpha: 0.10),
                    ),
                    child: SquadSkeleton(
                      width: 30,
                      height: 30,
                      shape: BoxShape.circle,
                      color: palette.rankTextColor,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SquadSkeleton(
                    width: 150,
                    height: 12,
                    borderRadius: 6,
                    color: palette.rankTextColor,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  SquadSkeleton(
                    width: 112,
                    height: 10,
                    borderRadius: 5,
                    color: palette.rankTextColor,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    "SYNCING SPOTLIGHT #$rank...",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.rankTextColor.withValues(alpha: 0.85),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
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

class ChampionSpotlightCard extends StatelessWidget {
  final int rank;
  final Map<String, dynamic>? data;
  final String Function(String) countryFlagBuilder;

  const ChampionSpotlightCard({
    super.key,
    required this.rank,
    required this.data,
    required this.countryFlagBuilder,
  });

  String get _badgeTitle {
    if (rank == 1) return 'SPOTLIGHT #1 CHAMPION';
    if (rank == 2) return 'SPOTLIGHT #2 FEATURE';
    return 'SPOTLIGHT #3 FEATURE';
  }

  IconData get _rankIcon {
    if (rank == 1) return Icons.workspace_premium_rounded;
    if (rank == 2) return Icons.military_tech_rounded;
    return Icons.stars_rounded;
  }

  double get _imageRotation {
    if (rank == 2) return 0.04;
    return -0.04;
  }

  Future<void> _launch(String url) async {
    try {
      final uri = Uri.tryParse(url);
      if (uri == null) return;
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Widget _buildProjectImage(String? imageUrl, Color tint) {
    Widget inner;
    if (imageUrl != null && imageUrl.startsWith('data:image')) {
      try {
        final bytes = base64Decode(imageUrl.split(',').last);
        inner = Image.memory(bytes, fit: BoxFit.cover, width: 92, height: 92);
      } catch (_) {
        inner = _imagePlaceholder(tint);
      }
    } else if (imageUrl != null && imageUrl.startsWith('http')) {
      inner = Image.network(
        imageUrl,
        fit: BoxFit.cover,
        width: 92,
        height: 92,
        errorBuilder: (_, __, ___) => _imagePlaceholder(tint),
        frameBuilder: (context, child, frame, wasSync) {
          if (wasSync) return child;
          return Stack(
            fit: StackFit.expand,
            children: [
              if (frame == null) _imagePlaceholder(tint),
              AnimatedOpacity(
                opacity: frame == null ? 0.0 : 1.0,
                duration: AppMotion.reduceMotion(context)
                    ? Duration.zero
                    : AppMotion.medium,
                child: child,
              ),
            ],
          );
        },
      );
    } else {
      inner = _imagePlaceholder(tint);
    }

    return Transform.rotate(
      angle: _imageRotation,
      child: Container(
        width: 92,
        height: 92,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.16),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(borderRadius: BorderRadius.circular(18), child: inner),
      ),
    );
  }

  Widget _imagePlaceholder(Color tint) {
    return Container(
      width: 92,
      height: 92,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Center(
        child: Icon(
          Icons.image_rounded,
          color: tint.withValues(alpha: 0.45),
          size: 30,
        ),
      ),
    );
  }

  Widget _buildCTAButton(_ProjectLinkType type, String? linkUrl) {
    final bool enabled = linkUrl != null && linkUrl.isNotEmpty;
    final String safeUrl = linkUrl ?? '';

    final String label;
    final IconData icon;
    switch (type) {
      case _ProjectLinkType.music:
        label = 'Listen on Spotify';
        icon = Icons.music_note_rounded;
        break;
      case _ProjectLinkType.app:
        label = 'Try on Google Play';
        icon = Icons.play_arrow_rounded;
        break;
      case _ProjectLinkType.social:
        label = 'Follow on Social';
        icon = Icons.camera_alt_rounded;
        break;
      case _ProjectLinkType.web:
        label = 'Open Project';
        icon = Icons.language_rounded;
        break;
    }

    return SquadPrimaryButton(
      label: label,
      trailingIcon: icon,
      height: 44,
      borderRadius: 14,
      onPressed: enabled ? () => _launch(safeUrl) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = _paletteFor(rank, AppPaletteScope.of(context));

    final String extractedName = PulseAnalyticsService.extractNickname(data);
    final String winnerHandle = extractedName.isUsable
        ? extractedName
        : (data?['winnerHandle'] as String?).orPlaceholder('Squad Member');
    final String country = (data?['country'] as String? ?? 'XX').toUpperCase();
    final String shoutout = (data?['shoutout'] as String?).orPlaceholder('');

    final String? projectImageUrl =
        data?['projectImageUrl'] as String? ?? data?['imageUrl'] as String?;
    final String? projectLinkUrl =
        data?['projectLinkUrl'] as String? ?? data?['externalLink'] as String?;
    final String? projectLinkTypeRaw = data?['projectLinkType'] as String?;
    final String? projectTitle = data?['projectTitle'] as String?;
    final String? projectCategory = data?['projectCategory'] as String?;

    final _ProjectLinkType linkType = _parseLinkType(projectLinkTypeRaw);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.gradientStart, palette.gradientEnd],
        ),
        borderRadius: BorderRadius.circular(AppRadii.hero),
        border: Border.all(
          color: palette.borderColor.withValues(alpha: 0.42),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.glowColor.withValues(alpha: 0.16),
            blurRadius: 24,
            spreadRadius: -8,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.hero),
        child: Stack(
          children: [
            Positioned(
              right: -70,
              top: -80,
              child: IgnorePointer(
                child: Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        palette.rankTextColor.withValues(alpha: 0.22),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: GlassMosaicOverlay(
                variant: rank,
                theme: palette.mosaicTheme,
                primaryTint: palette.rankTextColor,
                opacityMultiplier: 0.42,
                density: 0.7,
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppDepth.topSheen),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.max,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _rankIcon,
                              color: palette.rankTextColor,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  _badgeTitle,
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontFamily: AppFonts.body,
                                    color: palette.rankTextColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.10),
                          ),
                        ),
                        child: Text(
                          '${countryFlagBuilder(country)} $country',
                          style: TextStyle(
                            color: palette.rankTextColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildProjectImage(
                        projectImageUrl,
                        palette.rankTextColor,
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (projectCategory.isUsable) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.rankTextColor.withValues(
                                    alpha: 0.14,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.pill,
                                  ),
                                ),
                                child: Text(
                                  projectCategory!,
                                  style: TextStyle(
                                    color: palette.rankTextColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                            ],
                            Text(
                              projectTitle.orPlaceholder('@$winnerHandle'),
                              style: const TextStyle(
                                fontFamily: AppFonts.display,
                                color: Colors.white,
                                fontSize: 17.5,
                                fontWeight: FontWeight.w800,
                                height: 1.18,
                                letterSpacing: -0.4,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '@$winnerHandle',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (shoutout.isUsable) ...[
                              const SizedBox(height: 5),
                              Text(
                                shoutout,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                  height: 1.35,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  _buildCTAButton(linkType, projectLinkUrl),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
