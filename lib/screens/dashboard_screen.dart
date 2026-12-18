import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/sync_provider.dart';
import '../theme/app_theme.dart';
import '../utils/share_utils.dart';
import '../widgets/community_wave_hero.dart';
import '../widgets/creator_pitch_marquee.dart';
import '../widgets/home_spotlight_card.dart';
import '../widgets/premium_gradient_card.dart';
import '../widgets/pulse_stats_mosaic.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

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
                      SizedBox(height: isLandscape ? 6 : AppSpacing.sm),
                      _buildHeader(provider, compact: isLandscape),
                      SizedBox(height: isLandscape ? 6 : AppSpacing.md),
                      const CommunityWaveHero(),
                      const SizedBox(height: AppSpacing.sm),
                      const PulseStatsMosaic(),
                      const SizedBox(height: AppSpacing.xl),
                      const _SectionHeader(
                        eyebrow: 'FEATURED',
                        title: 'Daily spotlight',
                        subtitle: 'Top creators on the wave today',
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const HomeSpotlightCard(),
                      const SizedBox(height: AppSpacing.xl),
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

  Widget _buildPromoMarquee() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.navySurface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: AppColors.glassBorder, width: 1),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      child: Row(
        children: [
          const Icon(
            Icons.campaign_rounded,
            color: AppColors.mintAccent,
            size: 16,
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
                    stops: [0.0, 0.08, 0.92, 1.0],
                  ).createShader(bounds);
                },
                child: const CreatorPitchMarquee(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(SyncProvider provider, {bool compact = false}) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!compact) ...[
                Text(
                  'Welcome back 👋',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
              ],
              Text(
                provider.handle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    compact ? textTheme.headlineLarge : textTheme.displayMedium,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: provider.isActive
                ? AppColors.online.withValues(alpha: 0.12)
                : AppColors.surfaceRaised.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(
              color: provider.isActive
                  ? AppColors.online.withValues(alpha: 0.30)
                  : AppColors.glassBorder,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _StatusDot(active: provider.isActive),
              const SizedBox(width: 7),
              Text(
                provider.isActive ? 'Live' : 'Standby',
                style: textTheme.labelSmall?.copyWith(
                  color: provider.isActive
                      ? AppColors.mintAccent
                      : AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInviteCard(SyncProvider provider) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return PremiumGradientCard(
      category: PremiumCardCategory.communityInvite,
      waveVariant: 2,
      borderRadius: AppRadii.hero,
      padding: const EdgeInsets.all(18),
      onTap: () => shareSquadApp(provider),
      semanticLabel: 'Invite a friend to Squad',
      shadowOpacity: 0.18,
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
                  color: AppColors.goldAccent.withValues(alpha: 0.30),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: const Center(
              child: Icon(
                Icons.auto_awesome_rounded,
                color: AppColors.onAccent,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Invite a friend to Squad',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Grow your community network together.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.10),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
            child: const Center(
              child: Icon(
                Icons.arrow_forward_rounded,
                color: AppColors.textPrimary,
                size: 20,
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

  const _SectionHeader({
    required this.eyebrow,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow,
          style: textTheme.labelMedium?.copyWith(
            color: AppColors.cyanAccent,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.6,
          ),
        ),
        const SizedBox(height: 3),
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
    );
  }
}

class _StatusDot extends StatelessWidget {
  final bool active;

  const _StatusDot({required this.active});

  @override
  Widget build(BuildContext context) {
    final Color color = active ? AppColors.online : AppColors.textMuted;
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: active
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.7),
                  blurRadius: 6,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
    );
  }
}
