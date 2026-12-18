import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/explore_promo.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import '../utils/url_utils.dart';
import 'explore_comments_section.dart';
import 'explore_morph.dart';
import 'explore_rating_section.dart';
import 'explore_visuals.dart';
import 'pressable_scale.dart';
import 'squad_button.dart';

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
  final FocusNode _commentFocus = FocusNode();
  late bool _isLiked;
  late int _likesCount;

  ExplorePromo get _promo => widget.source.promo;

  @override
  void initState() {
    super.initState();
    _isLiked = false;
    // Same starting count as the previous spotlight card.
    _likesCount = 100 + (_promo.title.hashCode.abs() % 200);
  }

  @override
  void dispose() {
    _commentFocus.dispose();
    super.dispose();
  }

  void _toggleLike() {
    setState(() {
      _isLiked = !_isLiked;
      if (_isLiked) {
        _likesCount++;
      } else {
        _likesCount--;
      }
    });
  }

  Future<void> _shareFeature() async {
    final String msg =
        "Check out ${_promo.title} on My Squad! 🚀\n${_promo.link}";
    await Share.share(msg);
  }

  Future<void> _launchAd() async {
    final String formatted = formatWebsiteUrl(_promo.link);
    if (formatted.isEmpty) return;
    final Uri? url = Uri.tryParse(formatted);
    if (url != null) {
      try {
        await launchUrl(url, mode: LaunchMode.externalApplication);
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
    if (category.isEmpty) return 'Spotlight';
    return '${category[0].toUpperCase()}${category.substring(1)} spotlight';
  }

  @override
  Widget build(BuildContext context) {
    final ExplorePromo promo = _promo;
    final ExploreDetailMetrics metrics =
        ExploreDetailMetrics.of(context, promo.title);
    final ExploreCategoryStyle style =
        ExploreCategoryStyle.of(promo.category);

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
                  child: CustomScrollView(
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
                          0,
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
                                    height: 1.5,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 14),
                              ExploreRatingSection(promoId: promo.id),
                              const SizedBox(height: 14),
                              _buildActionsRow(context),
                              const SizedBox(height: 12),
                              _buildCta(),
                              const SizedBox(height: 20),
                              ExploreCommentsList(promoId: promo.id),
                              const SizedBox(height: 8),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ExploreCommentComposer(
                promoId: promo.id,
                focusNode: _commentFocus,
                horizontalPadding: metrics.contentLeft,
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
                          const Spacer(),
                          ExploreGlassIconButton(
                            icon: Icons.ios_share_rounded,
                            tooltip: 'Share spotlight',
                            onTap: _shareFeature,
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
                              borderRadius:
                                  BorderRadius.circular(AppRadii.pill),
                              border: Border.all(
                                color: AppColors.cyanAccent
                                    .withValues(alpha: 0.55),
                              ),
                            ),
                            child: Text(
                              _badgeLabel(),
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
          child: _ActionTile(
            icon: _isLiked
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            iconColor:
                _isLiked ? AppColors.danger : AppColors.textSecondary,
            label: '$_likesCount',
            semanticLabel: _isLiked ? 'Unlike' : 'Like',
            onTap: _toggleLike,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ActionTile(
            icon: Icons.chat_bubble_outline_rounded,
            iconColor: AppColors.textSecondary,
            label: 'Comment',
            semanticLabel: 'Write a comment',
            onTap: () => _commentFocus.requestFocus(),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ActionTile(
            icon: Icons.ios_share_rounded,
            iconColor: AppColors.textSecondary,
            label: 'Share',
            semanticLabel: 'Share spotlight',
            onTap: _shareFeature,
          ),
        ),
      ],
    );
  }

  Widget _buildCta() {
    final bool hasLink = _promo.link.trim().isNotEmpty;
    return SquadPrimaryButton(
      label: 'Explore feature',
      trailingIcon: Icons.arrow_outward_rounded,
      height: 48,
      onPressed: hasLink ? _launchAd : null,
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
    final bool reduce = AppMotion.reduceMotion(context);
    return SquadPressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      pressedScale: 0.95,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.navySurface.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(AppRadii.cardSmall),
          border: Border.all(color: AppColors.glassBorder),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  duration: reduce ? Duration.zero : AppMotion.fast,
                  transitionBuilder: (
                    Widget child,
                    Animation<double> animation,
                  ) {
                    return ScaleTransition(scale: animation, child: child);
                  },
                  child: Icon(
                    icon,
                    key: ValueKey<IconData>(icon),
                    color: iconColor,
                    size: 18,
                  ),
                ),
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
        final double progress =
            ((raw - start) / (1.0 - start)).clamp(0.0, 1.0);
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
