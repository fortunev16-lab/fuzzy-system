import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/sync_provider.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import '../utils/share_utils.dart';
import '../widgets/community_wave_hero.dart';
import '../widgets/creator_pitch_marquee.dart';
import '../widgets/home_spotlight_card.dart';
import '../widgets/mosaic_tile.dart';
import '../widgets/pulse_stats_mosaic.dart';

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
  void dispose() {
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
                      _buildPromoMarquee(),
                      SizedBox(height: isLandscape ? 6 : AppSpacing.md),
                      _buildHeader(provider, compact: isLandscape),
                      SizedBox(height: isLandscape ? 6 : AppSpacing.md),
                      const CommunityWaveHero(),
                      const SizedBox(height: AppSpacing.sm),
                      const PulseStatsMosaic(),
                      const SizedBox(height: AppSpacing.sectionSpace),
                      _SectionHeader(
                        eyebrow: 'FEATURED',
                        title: 'Daily spotlight',
                        subtitle: 'Top creators on the wave today',
                        actionLabel: 'Rankings',
                        onAction: widget.onOpenLeaderboard,
                      ),
                      const SizedBox(height: AppSpacing.headerGap),
                      const HomeSpotlightCard(),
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

  /// Slim announcement ticker with a lit, tinted glass strip.
  Widget _buildPromoMarquee() {
    return Semantics(
      container: true,
      label: 'Announcements',
      child: ExcludeSemantics(
        child: Container(
          height: 36,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            gradient: const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xFF122A33), Color(0xFF111B2B)],
            ),
            border: Border.all(
              color: AppColors.mintAccent.withValues(alpha: 0.18),
              width: 1,
            ),
            boxShadow: AppElevation.level1,
          ),
          padding: const EdgeInsets.only(left: 6, right: 10),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.mintAccent.withValues(alpha: 0.14),
                ),
                child: const Icon(
                  Icons.campaign_rounded,
                  color: AppColors.mintAccent,
                  size: 14,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: ClipRect(
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (Rect bounds) {
                      return const LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.white,
                          Colors.white,
                          Colors.transparent,
                        ],
                        stops: [0.0, 0.06, 0.94, 1.0],
                      ).createShader(bounds);
                    },
                    child: const CreatorPitchMarquee(),
                  ),
                ),
              ),
            ],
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

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.cyanAccent,
                  fontSize: 10,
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
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        _StatusPill(active: provider.isActive),
      ],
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
                  style: textTheme.titleSmall?.copyWith(
                    fontFamily: AppFonts.display,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                if (code.isEmpty)
                  Text(
                    'Grow your community network together.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(fontSize: 11.5),
                  )
                else
                  Row(
                    children: [
                      Text(
                        'YOUR CODE',
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 9,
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
                              color:
                                  AppColors.goldAccent.withValues(alpha: 0.30),
                            ),
                          ),
                          child: Text(
                            code,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: AppFonts.body,
                              color: AppColors.amberSoft,
                              fontSize: 10.5,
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

class _StatusPill extends StatelessWidget {
  final bool active;

  const _StatusPill({required this.active});

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color color = active ? AppColors.online : AppColors.textSecondary;
    return Semantics(
      label: active ? 'Status: live on the wave' : 'Status: standby',
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: AppMotion.duration(context, AppMotion.base),
        curve: AppMotion.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active
              ? AppColors.online.withValues(alpha: 0.12)
              : AppColors.navySurface.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(
            color: active
                ? AppColors.online.withValues(alpha: 0.32)
                : AppColors.glassBorder,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: active ? AppColors.online : AppColors.textMuted,
                shape: BoxShape.circle,
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: AppColors.online.withValues(alpha: 0.65),
                          blurRadius: 6,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
            ),
            const SizedBox(width: 7),
            Text(
              active ? 'Live' : 'Standby',
              style: textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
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
                        fontSize: 10,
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
                const SizedBox(height: 2),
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
              minimumSize: const Size(48, 40),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
