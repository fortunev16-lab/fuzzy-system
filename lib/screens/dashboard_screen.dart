import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/sync_provider.dart';
import '../theme/app_chrome.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import '../utils/share_utils.dart';
import '../widgets/community_wave_hero.dart';
import '../widgets/home_spotlight_card.dart';
import '../widgets/hub_notice_strip.dart';
import '../widgets/mosaic_tile.dart';
import '../widgets/pulse_stats_mosaic.dart';
import 'collab_board_screen.dart';

class DashboardPage extends StatefulWidget {
  /// Opens the leaderboard tab. Used by the spotlight section link.
  final VoidCallback? onOpenLeaderboard;

  const DashboardPage({super.key, this.onOpenLeaderboard});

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
      duration: AppMotion.reduceMotion(context)
          ? Duration.zero
          : AppMotion.medium,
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
                      const PulseStatsMosaic(),
                      const SizedBox(height: AppSpacing.sectionSpace),
                      _SectionHeader(
                        eyebrow: 'FEATURED',
                        title: "Today's spotlight",
                        subtitle: 'Featured projects on the wave',
                        actionLabel: 'Rankings',
                        onAction: widget.onOpenLeaderboard,
                      ),
                      const SizedBox(height: AppSpacing.headerGap),
                      const HomeSpotlightCard(),
                      const SizedBox(height: AppSpacing.md),
                      _buildCollabCard(),
                      const SizedBox(height: AppSpacing.sectionSpace),
                      _buildInviteCard(provider),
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
            fontSize: 10.5,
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
  Widget _buildCollabCard() {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return MosaicTile(
      borderRadius: AppRadii.card + 2,
      elevation: 1,
      accent: AppColors.purpleAccent,
      baseColor: const Color(0xFF172038),
      mosaicVariant: 5,
      mosaicOpacity: 0.44,
      padding: const EdgeInsets.all(16),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CollabBoardScreen()),
        );
      },
      semanticLabel: 'Open the Collab board',
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.purpleAccent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.purpleAccent.withValues(alpha: 0.3),
              ),
            ),
            child: const Center(
              child: Icon(
                Icons.handshake_rounded,
                color: AppColors.purpleAccent,
                size: 21,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'BUILDERS',
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.purpleAccent,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Collab board',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(fontSize: 15.5),
                ),
                const SizedBox(height: 2),
                Text(
                  'Need a designer, tester or co-builder? Post it or lend a hand.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textMuted,
            size: 20,
          ),
        ],
      ),
    );
  }

  /// Gold-accented invite tile. Tapping it shares the app with the member's
  /// referral code, through the same share helper as before.
  Widget _buildInviteCard(SyncProvider provider) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String code = provider.referralCode;

    return MosaicTile(
      borderRadius: AppRadii.card + 2,
      elevation: 1,
      accent: AppColors.goldAccent,
      baseColor: const Color(0xFF19202F),
      mosaicVariant: 1,
      mosaicOpacity: 0.45,
      padding: const EdgeInsets.all(16),
      onTap: () => shareSquadApp(provider),
      semanticLabel: code.isEmpty
          ? 'Invite a friend to Squad'
          : 'Invite a friend to Squad. Your code is $code.',
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: AppColors.goldGradient,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: AppColors.goldAccent.withValues(alpha: 0.28),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: const Center(
              child: Icon(
                Icons.auto_awesome_rounded,
                color: AppColors.onAccent,
                size: 21,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Invite a friend to Squad',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(fontSize: 15.5),
                ),
                const SizedBox(height: 5),
                if (code.isEmpty)
                  Text(
                    'Grow your community network together.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(fontSize: 12.5),
                  )
                else
                  Row(
                    children: [
                      Text(
                        'YOUR CODE',
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 10.5,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.goldAccent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: AppColors.goldAccent.withValues(
                                alpha: 0.30,
                              ),
                            ),
                          ),
                          child: Text(
                            code,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: AppFonts.body,
                              color: AppColors.amberSoft,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.goldAccent.withValues(alpha: 0.14),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.goldAccent.withValues(alpha: 0.24),
              ),
            ),
            child: const Center(
              child: Icon(
                Icons.ios_share_rounded,
                color: AppColors.amberSoft,
                size: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionHeader({
    required this.eyebrow,
    required this.title,
    this.subtitle,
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
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(title, style: textTheme.headlineSmall),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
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
