import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/explore_promo.dart';
import '../services/explore_bookmarks_service.dart';
import '../services/explore_engagement_service.dart';
import '../services/promotion_stats_service.dart';
import '../services/quest_service.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import '../utils/url_utils.dart';
import 'builder_feedback_section.dart';
import 'explore_comments_section.dart';
import 'explore_morph.dart';
import 'explore_rating_section.dart';
import 'explore_visuals.dart';
import 'mosaic_tile.dart';
import 'squad_button.dart';
import 'squad_sheet.dart';

/// Full-screen Explore spotlight detail.
///
/// The header image and title are drawn by the morph transition until it
/// settles, then this view shows its own copies at the exact same rects.
/// Ratings and comments live in their own widgets so stream updates never
/// rebuild this page during the transition.
class ExploreDetailView extends StatefulWidget {
  final ExploreMorphSource source;
  final ValueNotifier<bool> settled;
  final bool reduceMotion;
  final Animation<double>? revealAnimation;
  final VoidCallback? onDismissDragStart;
  final ValueChanged<double>? onDismissDragUpdate;
  final ValueChanged<double>? onDismissDragEnd;

  const ExploreDetailView({
    super.key,
    required this.source,
    required this.settled,
    required this.reduceMotion,
    this.revealAnimation,
    this.onDismissDragStart,
    this.onDismissDragUpdate,
    this.onDismissDragEnd,
  });

  @override
  State<ExploreDetailView> createState() => _ExploreDetailViewState();
}

class _ExploreDetailViewState extends State<ExploreDetailView> {
  final ScrollController _scrollController = ScrollController();
  ExplorePromo get _promo => widget.source.promo;

  @override
  void initState() {
    super.initState();
    unawaited(ExploreBookmarksService.instance.load());
    if (!_promo.isPromote) {
      unawaited(PromotionStatsService.instance.recordView(_promo.id));
    }
    unawaited(QuestService.instance.noteEvent('explore'));
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _openComments() {
    FocusManager.instance.primaryFocus?.unfocus();
    showSquadSheet<void>(
      context: context,
      builder: (_) => _CommentsSheet(promoId: _promo.id),
    );
  }

  Future<void> _shareFeature() async {
    final String msg = "Check out ${_promo.title} on My Squad!\n${_promo.link}";
    final ShareResult result = await Share.share(msg);
    // Only count the share quest when the member really shared something.
    if (result.status == ShareResultStatus.dismissed) return;
    unawaited(QuestService.instance.noteEvent('share'));
  }

  Future<void> _launchAd() async {
    final String formatted = formatWebsiteUrl(_promo.link);
    if (formatted.isEmpty) return;
    final Uri? url = Uri.tryParse(formatted);
    if (url != null) {
      try {
        final bool opened = await launchUrl(
          url,
          mode: LaunchMode.externalApplication,
        );
        if (opened && !_promo.isPromote) {
          unawaited(PromotionStatsService.instance.recordClick(_promo.id));
        }
      } catch (e) {
        debugPrint('SYSLOG: Could not launch ad URL $formatted: $e');
      }
    }
  }

  String _badgeLabel() {
    if (_promo.isPromote) return 'FEATURED';
    final String category = _promo.category.trim();
    if (category.isEmpty) return 'FEATURED';
    return category.toUpperCase();
  }

  String _subtitle() {
    if (_promo.isPromote) return 'Promote your project';
    final String category = _promo.category.trim();
    if (category.isEmpty) return 'Listing';
    return '${category[0].toUpperCase()}${category.substring(1)} listing';
  }

  @override
  Widget build(BuildContext context) {
    final ExplorePromo promo = _promo;
    final ExploreDetailMetrics metrics = ExploreDetailMetrics.of(
      context,
      promo.title,
    );
    final ExploreCategoryStyle style = ExploreCategoryStyle.of(
      promo.category,
      palette: AppPaletteScope.of(context),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // When the keyboard opens the body gets short. Shrink the header so
        // the content and the composer stay usable without overflow.
        final double headerHeight =
            constraints.maxHeight < metrics.headerHeight + 190
                ? math.max(88.0, constraints.maxHeight * 0.28)
                : metrics.headerHeight;

        return Scaffold(
          backgroundColor: Colors.transparent,
          resizeToAvoidBottomInset: true,
          body: Column(
            children: [
              _buildHeader(context, promo, style, headerHeight),
              Expanded(
                child: _Reveal(
                  animation: widget.revealAnimation,
                  reduceMotion: widget.reduceMotion,
                  child: Scrollbar(
                    controller: _scrollController,
                    child: CustomScrollView(
                      controller: _scrollController,
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      slivers: [
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            metrics.contentLeft,
                            metrics.titleGap,
                            metrics.contentLeft,
                            MediaQuery.viewPaddingOf(context).bottom + 20,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ValueListenableBuilder<bool>(
                                  valueListenable: widget.settled,
                                  builder: (
                                    BuildContext context,
                                    bool show,
                                    Widget? child,
                                  ) {
                                    return Opacity(
                                      opacity: show ? 1 : 0,
                                      child: child,
                                    );
                                  },
                                  child: Text(
                                    promo.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: ExploreDetailMetrics.titleTextStyle,
                                  ),
                                ),
                                if (promo.description.trim().isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    promo.description,
                                    style: const TextStyle(
                                      fontFamily: AppFonts.body,
                                      color: AppColors.textSecondary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      height: 1.55,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 16),
                                ExploreRatingSection(
                                  promoId: promo.id,
                                  category: promo.category,
                                ),
                                const SizedBox(height: 10),
                                BuilderFeedbackSection(
                                  promoId: promo.id,
                                  promoTitle: promo.title,
                                  ownerUid: promo.ownerUid,
                                ),
                                const SizedBox(height: 14),
                                _buildCta(),
                                const SizedBox(height: 10),
                                _buildActionsRow(context),
                                const SizedBox(height: 12),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(
    BuildContext context,
    ExplorePromo promo,
    ExploreCategoryStyle style,
    double headerHeight,
  ) {
    final double statusTop = MediaQuery.paddingOf(context).top;

    Widget dragWrapper(Widget child) {
      if (widget.reduceMotion) return child;
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragStart: (_) => widget.onDismissDragStart?.call(),
        onVerticalDragUpdate: (DragUpdateDetails details) {
          final double height = MediaQuery.sizeOf(context).height;
          if (height <= 0) return;
          final double delta = details.primaryDelta ?? 0;
          widget.onDismissDragUpdate?.call(delta / (height * 0.42));
        },
        onVerticalDragEnd: (DragEndDetails details) {
          widget.onDismissDragEnd?.call(details.primaryVelocity ?? 0);
        },
        child: child,
      );
    }

    return SizedBox(
      height: headerHeight,
      child: ValueListenableBuilder<bool>(
        valueListenable: widget.settled,
        builder: (BuildContext context, bool show, Widget? child) {
          final bool reduce = widget.reduceMotion;
          final Duration fade = reduce ? Duration.zero : AppMotion.medium;
          return dragWrapper(
            Stack(
              fit: StackFit.expand,
              children: [
                if (show) ...[
                  ExploreImage(
                    src: promo.imageUrl,
                    fallbackAccent: style.accent,
                  ),
                  const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(gradient: exploreImageFade),
                    ),
                  ),
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.45),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.5],
                        ),
                      ),
                    ),
                  ),
                ],
                Positioned(
                  top: statusTop + 8,
                  left: 12,
                  right: 12,
                  child: IgnorePointer(
                    ignoring: !show,
                    child: AnimatedOpacity(
                      opacity: show ? 1 : 0,
                      duration: fade,
                      curve: AppMotion.easeOut,
                      child: Row(
                        children: [
                          ExploreGlassIconButton(
                            icon: Icons.arrow_back_rounded,
                            tooltip: 'Back',
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: IgnorePointer(
                    ignoring: !show,
                    child: AnimatedOpacity(
                      opacity: show ? 1 : 0,
                      duration: fade,
                      curve: AppMotion.easeOut,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.46),
                              borderRadius: BorderRadius.circular(
                                AppRadii.pill,
                              ),
                              border: Border.all(
                                color: AppColors.cyanAccent.withValues(
                                  alpha: 0.55,
                                ),
                              ),
                            ),
                            child: Text(
                              _badgeLabel(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: AppFonts.body,
                                color: AppColors.cyanAccent,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _subtitle(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: AppFonts.body,
                                color: style.accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildActionsRow(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _CommentsActionTile(promoId: _promo.id, onTap: _openComments),
        ),
        const SizedBox(width: 8),
        Expanded(child: _SaveActionTile(promo: _promo)),
        const SizedBox(width: 8),
        Expanded(
          child: _ActionTile(
            icon: Icons.ios_share_rounded,
            iconColor: AppColors.textSecondary,
            label: 'Share',
            semanticLabel: 'Share listing',
            onTap: _shareFeature,
          ),
        ),
      ],
    );
  }

  Widget _buildCta() {
    final bool hasLink = _promo.link.trim().isNotEmpty;
    return SquadPrimaryButton(
      label: 'Open link',
      trailingIcon: Icons.arrow_outward_rounded,
      height: 48,
      onPressed: hasLink ? _launchAd : null,
    );
  }
}

/// Saves or removes this listing from the local Explore Saved list.
class _SaveActionTile extends StatelessWidget {
  final ExplorePromo promo;

  const _SaveActionTile({required this.promo});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ExploreBookmarksService.instance,
      builder: (BuildContext context, Widget? _) {
        final bool saved = ExploreBookmarksService.instance.isSaved(promo.id);
        return _ActionTile(
          icon: saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
          iconColor: saved ? AppColors.cyanAccent : AppColors.textSecondary,
          label: saved ? 'Saved' : 'Save',
          semanticLabel:
              saved ? 'Remove from saved listings' : 'Save this listing',
          onTap: () => unawaited(
            ExploreBookmarksService.instance.toggle(promo),
          ),
        );
      },
    );
  }
}

/// Comment action that shows the live comment count and opens the comments
/// sheet. The composer lives inside the sheet, not over the detail page.
class _CommentsActionTile extends StatelessWidget {
  final String promoId;
  final VoidCallback onTap;

  const _CommentsActionTile({required this.promoId, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ExploreComment>>(
      stream: ExploreEngagementService.instance.commentsStream(promoId),
      builder: (context, snapshot) {
        final int count = snapshot.data?.length ?? 0;
        return _ActionTile(
          icon: Icons.chat_bubble_outline_rounded,
          iconColor: AppColors.textSecondary,
          label: count > 0 ? 'Comments ($count)' : 'Comments',
          semanticLabel: count > 0 ? 'Open $count comments' : 'Open comments',
          onTap: onTap,
        );
      },
    );
  }
}

class _CommentsSheet extends StatefulWidget {
  final String promoId;

  const _CommentsSheet({required this.promoId});

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final double sheetHeight = MediaQuery.sizeOf(context).height * 0.86;
    const BorderRadius radius = BorderRadius.vertical(
      top: Radius.circular(AppRadii.sheet),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: SizedBox(
            height: sheetHeight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.deepNavy,
                borderRadius: radius,
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: ClipRRect(
                borderRadius: radius,
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 6, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: StreamBuilder<List<ExploreComment>>(
                              stream: ExploreEngagementService.instance
                                  .commentsStream(widget.promoId),
                              builder: (context, snapshot) {
                                final int count = snapshot.data?.length ?? 0;
                                return Text(
                                  count > 0 ? 'Comments ($count)' : 'Comments',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontSize: 18),
                                );
                              },
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close comments',
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.textSecondary,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Scrollbar(
                        controller: _scrollController,
                        child: SingleChildScrollView(
                          controller: _scrollController,
                          physics: const BouncingScrollPhysics(),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                          child: ExploreCommentsList(promoId: widget.promoId),
                        ),
                      ),
                    ),
                    ExploreCommentComposer(
                      promoId: widget.promoId,
                      focusNode: _focusNode,
                      horizontalPadding: 16,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String semanticLabel;
  final VoidCallback onTap;

  const _ActionTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MosaicTile(
      onTap: onTap,
      semanticLabel: semanticLabel,
      pressedScale: 0.95,
      borderRadius: AppRadii.cardSmall,
      elevation: 1,
      enableMosaic: false,
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      accent: AppColors.cyanAccent,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: iconColor, size: 18),
              const SizedBox(width: 5),
              Text(
                label,
                maxLines: 1,
                style: const TextStyle(
                  fontFamily: AppFonts.body,
                  color: AppColors.textPrimary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fades and lifts the detail content in after the morph begins. When the
/// animation settles it returns the child directly (no extra layers).
class _Reveal extends StatelessWidget {
  final Animation<double>? animation;
  final bool reduceMotion;
  final Widget child;

  const _Reveal({
    required this.animation,
    required this.reduceMotion,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final Animation<double>? anim = animation;
    if (reduceMotion || anim == null) return child;
    return AnimatedBuilder(
      animation: anim,
      child: child,
      builder: (BuildContext context, Widget? child) {
        final double raw = anim.value.clamp(0.0, 1.0);
        if (raw >= 1.0) return child!;
        const double start = 0.20;
        final double progress = ((raw - start) / (1.0 - start)).clamp(0.0, 1.0);
        final double eased = Curves.easeOutCubic.transform(progress);
        return Opacity(
          opacity: eased,
          child: Transform.translate(
            offset: Offset(0, (1.0 - eased) * 22.0),
            child: child,
          ),
        );
      },
    );
  }
}
