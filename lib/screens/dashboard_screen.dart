import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/sync_provider.dart';
import '../theme/app_chrome.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import '../utils/share_utils.dart';
import '../widgets/bento_action_tile.dart';
import '../widgets/community_wave_hero.dart';
import '../widgets/home_spotlight_card.dart';
import '../widgets/hub_notice_strip.dart';
import '../widgets/pulse_stats_mosaic.dart';
import 'collab_board_screen.dart';

class DashboardPage extends StatefulWidget {
  /// Opens the leaderboard tab. Used by the spotlight section link.
  final VoidCallback? onOpenLeaderboard;

  /// Opens the Me tab to show the full weekly streak calendar.
  final VoidCallback? onOpenProfile;

  const DashboardPage({
    super.key,
    this.onOpenLeaderboard,
    this.onOpenProfile,
  });

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage>
    with AutomaticKeepAliveClientMixin {
  final ScrollController _scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    AppChrome.tabReselectTick.addListener(_onTabReselect);
  }

  void _onTabReselect() {
    if (AppChrome.lastReselectedTab != 0) return;
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration:
          AppMotion.reduceMotion(context) ? Duration.zero : AppMotion.medium,
      curve: AppMotion.easeOut,
    );
  }

  @override
  void dispose() {
    AppChrome.tabReselectTick.removeListener(_onTabReselect);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final SyncProvider provider = context.watch<SyncProvider>();
    final AppPalette palette = AppPaletteScope.of(context);
    final bool compact = MediaQuery.sizeOf(context).width < 360;
    final double gutter = compact ? AppSpacing.pageXCompact : AppSpacing.pageX;
    final double bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final bool isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    return PrimaryScrollController(
      controller: _scrollController,
      child: SafeArea(
        bottom: false,
        child: Scrollbar(
          controller: _scrollController,
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                gutter,
                isLandscape ? AppSpacing.xs : AppSpacing.sm,
                gutter,
                bottomInset + AppSpacing.navClearance + AppSpacing.md,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const HubNoticeStrip(),
                      SizedBox(height: isLandscape ? 6 : AppSpacing.sm),
                      _buildHeader(provider, compact: isLandscape),
                      SizedBox(height: isLandscape ? 6 : 14),
                      const CommunityWaveHero(),
                      const SizedBox(height: AppSpacing.sm),
                      PulseStatsMosaic(onOpenProfile: widget.onOpenProfile),
                      const SizedBox(height: AppSpacing.sectionSpace),
                      _SectionHeader(
                        eyebrow: 'FEATURED',
                        title: "Today's spotlight",
                        actionLabel: 'Rankings',
                        onAction: widget.onOpenLeaderboard,
                      ),
                      const SizedBox(height: AppSpacing.headerGap),
                      const HomeSpotlightCard(),
                      const SizedBox(height: AppSpacing.md),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: _buildCollabCard(palette)),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(child: _buildInviteCard(provider, palette)),
                          ],
                        ),
                      ),
                      if (isLandscape) const SizedBox(height: AppSpacing.sm),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(SyncProvider provider, {bool compact = false}) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int hour = DateTime.now().hour;
    final String greeting = hour < 12
        ? 'Good morning'
        : (hour < 17 ? 'Good afternoon' : 'Good evening');

    // The status pill lives on the hero only, so the header stays quiet.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          greeting.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.labelMedium?.copyWith(
            color: AppColors.cyanAccent,
            fontSize: 11,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            provider.handle,
            maxLines: 1,
            style: compact
                ? textTheme.headlineLarge
                : textTheme.displayMedium?.copyWith(fontSize: 30),
          ),
        ),
      ],
    );
  }

  /// Calm entry to the Collab board: find a teammate or lend a skill.
  Widget _buildCollabCard(AppPalette palette) {
    final Color accent = palette.purpleAccent;
    return BentoActionTile(
      icon: Icons.handshake_rounded,
      accent: accent,
      eyebrow: 'BUILDERS',
      title: 'Collab board',
      subtitle: 'Find a teammate or lend a skill.',
      baseColor: palette.cardSurface,
      mosaicVariant: 5,
      mosaicOpacity: 0.42,
      trailing: BentoArrowBadge(accent: accent),
      semanticLabel: 'Open the Collab board',
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CollabBoardScreen()),
        );
      },
    );
  }

  /// Theme-accented invite tile. Tapping it shares the app with the member's
  /// referral code, through the same share helper as before.
  Widget _buildInviteCard(SyncProvider provider, AppPalette palette) {
    final String code = provider.referralCode;
    final Color accent = palette.accent;
    final Color accentText = palette.iceCyan;

    return BentoActionTile(
      icon: Icons.auto_awesome_rounded,
      accent: accent,
      accentText: accentText,
      gradientIcon: true,
      gradientEnd: palette.glowTop,
      eyebrow: 'INVITE',
      title: 'Invite a friend',
      subtitle: code.isEmpty
          ? 'Grow your community network together.'
          : 'Share your code. Grow the squad.',
      baseColor: palette.cardSurface,
      mosaicVariant: 1,
      mosaicOpacity: 0.44,
      trailing: BentoArrowBadge(
        accent: accent,
        iconColor: accentText,
        icon: Icons.ios_share_rounded,
      ),
      footer: code.isEmpty
          ? null
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: accent.withValues(alpha: 0.30)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.key_rounded,
                    color: accentText,
                    size: 12,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      code,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppFonts.body,
                        color: accentText,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
      onTap: () => shareSquadApp(provider),
      semanticLabel: code.isEmpty
          ? 'Invite a friend to Squad'
          : 'Invite a friend to Squad. Your code is $code.',
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionHeader({
    required this.eyebrow,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 3,
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppColors.cyanAccent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      eyebrow,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.cyanAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(title, style: textTheme.headlineSmall),
            ],
          ),
        ),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(width: AppSpacing.xs),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 44),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              foregroundColor: AppColors.cyanAccent,
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  actionLabel!,
                  style: const TextStyle(
                    fontFamily: AppFonts.body,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(Icons.chevron_right_rounded, size: 17),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
