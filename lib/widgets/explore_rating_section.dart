import 'dart:async';

import 'package:flutter/material.dart';

import '../services/explore_engagement_service.dart';
import '../services/app_sounds.dart';
import '../services/explore_interest_service.dart';
import '../services/quest_service.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import '../utils/app_haptics.dart';
import 'mosaic_tile.dart';
import 'pressable_scale.dart';

/// Redesigned star rating card for one Explore spotlight.
/// Keeps the existing real-time rating stream and save behaviour.
class ExploreRatingSection extends StatefulWidget {
  final String promoId;
  final String category;

  const ExploreRatingSection({
    super.key,
    required this.promoId,
    this.category = '',
  });

  @override
  State<ExploreRatingSection> createState() => _ExploreRatingSectionState();
}

class _ExploreRatingSectionState extends State<ExploreRatingSection> {
  StreamSubscription<ExploreRatingSummary>? _ratingSub;
  ExploreRatingSummary _summary = const ExploreRatingSummary.empty();
  int? _myRating;
  int? _savedRating;
  int? _optimisticRating;
  int? _queuedRating;
  bool _sendingRating = false;
  bool _failed = false;

  String get _promoId => widget.promoId.trim();

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant ExploreRatingSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.promoId != widget.promoId ||
        oldWidget.category != widget.category) {
      _ratingSub?.cancel();
      _ratingSub = null;
      _summary = const ExploreRatingSummary.empty();
      _myRating = null;
      _savedRating = null;
      _optimisticRating = null;
      _queuedRating = null;
      _failed = false;
      _subscribe();
    }
  }

  void _subscribe() {
    if (_promoId.isEmpty) return;
    _ratingSub = ExploreEngagementService.instance
        .ratingStream(_promoId)
        .listen(
          (ExploreRatingSummary summary) {
            if (!mounted) return;
            setState(() {
              _summary = summary;
              if (_optimisticRating == null) {
                _myRating = summary.myRating;
                if (!_sendingRating) _savedRating = summary.myRating;
              } else if (summary.myRating == _optimisticRating) {
                _myRating = summary.myRating;
                _optimisticRating = null;
              }
              _failed = false;
            });
          },
          onError: (Object error) {
            debugPrint('SYSLOG: Rating stream failed: $error');
            if (!mounted) return;
            setState(() => _failed = true);
          },
        );
  }

  @override
  void dispose() {
    _ratingSub?.cancel();
    super.dispose();
  }

  void _rate(int rating) {
    if (_promoId.isEmpty) return;
    setState(() {
      _myRating = rating;
      _optimisticRating = rating;
      _queuedRating = rating;
    });
    unawaited(_flushRating());
  }

  void _snack(String message, {int seconds = 2}) {
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
      context,
    );
    if (messenger == null || !messenger.mounted) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: Duration(seconds: seconds),
      ),
    );
  }

  /// Sends the latest chosen rating. Rapid taps queue and only the newest
  /// value is written after the request in flight finishes.
  Future<void> _flushRating() async {
    if (_sendingRating) return;
    _sendingRating = true;
    bool savedAny = false;
    try {
      while (_queuedRating != null) {
        final int target = _queuedRating!;
        final int? previous = _savedRating;
        _queuedRating = null;
        try {
          await ExploreEngagementService.instance.setRating(
            _promoId,
            target,
            previousRating: previous,
          );
          _savedRating = target;
          savedAny = true;
          unawaited(QuestService.instance.noteEvent('rate'));
        } catch (error) {
          debugPrint('SYSLOG: Rating save failed: $error');
          AppHaptics.warning();
          AppSounds.cue(AppSound.error);
          // A newer tap replaced this one; try that value instead.
          if (_queuedRating != null) continue;
          if (mounted) {
            setState(() {
              _optimisticRating = null;
              _myRating = previous;
              _savedRating = previous;
            });
            _snack(
              'Could not save your rating. Check your connection and try again.',
              seconds: 3,
            );
          }
          return;
        }
      }
      if (savedAny) {
        AppSounds.cue(AppSound.success);
        if (widget.category.trim().isNotEmpty) {
          unawaited(
            ExploreInterestService.instance.boost(
              widget.category,
              amount: ExploreInterestService.ratingBoost,
            ),
          );
        }
        if (mounted) _snack('Rating saved');
      }
    } finally {
      _sendingRating = false;
      if (_queuedRating != null && mounted) unawaited(_flushRating());
    }
  }

  String _fillFor(int index, double displayRating) {
    if (displayRating >= index + 1.0) return 'full';
    if (displayRating > index) return 'half';
    return 'empty';
  }

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);
    final bool hasRatings = _summary.count > 0;
    final double displayRating =
        _myRating?.toDouble() ?? (hasRatings ? _summary.average : 0.0);

    final String scoreText = hasRatings
        ? _summary.average.toStringAsFixed(1)
        : (_myRating != null ? _myRating!.toStringAsFixed(1) : '\u2014');

    final String countLabel;
    if (_failed && !hasRatings) {
      countLabel = 'Rating unavailable';
    } else if (!hasRatings) {
      countLabel = 'No ratings yet';
    } else {
      countLabel =
          '${_summary.count} ${_summary.count == 1 ? 'rating' : 'ratings'}';
    }

    final String helper;
    if (_myRating != null) {
      helper = 'You rated $_myRating of 5';
    } else if (_failed && !hasRatings) {
      helper = 'Check your connection and try again.';
    } else {
      helper = 'Tap a star to rate';
    }

    return MosaicTile(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      borderRadius: AppRadii.card,
      elevation: 1,
      accent: AppColors.cyanAccent,
      mosaicOpacity: 0.35,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      scoreText,
                      maxLines: 1,
                      style: const TextStyle(
                        fontFamily: AppFonts.display,
                        color: AppColors.textPrimary,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        height: 1.0,
                        letterSpacing: -0.8,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 4, bottom: 3),
                      child: Text(
                        '/ 5',
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: AppFonts.body,
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      countLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontFamily: AppFonts.body,
                        color: AppColors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                    if (hasRatings && _myRating != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Your pick',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontFamily: AppFonts.body,
                          color: AppColors.cyanAccent,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List<Widget>.generate(5, (int index) {
              final String fill = _fillFor(index, displayRating);
              return _RatingStar(
                key: ValueKey<int>(index),
                index: index,
                fill: fill,
                myRating: _myRating,
                disabled: false,
                reduceMotion: reduce,
                onTap: () => _rate(index + 1),
              );
            }),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Icon(
                _myRating != null
                    ? Icons.check_circle_rounded
                    : Icons.touch_app_rounded,
                size: 13,
                color: _myRating != null
                    ? AppColors.success
                    : AppColors.textMuted,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  helper,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppFonts.body,
                    color: _myRating != null
                        ? AppColors.success
                        : AppColors.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RatingStar extends StatefulWidget {
  final int index;
  final String fill;
  final int? myRating;
  final bool disabled;
  final bool reduceMotion;
  final VoidCallback onTap;

  const _RatingStar({
    super.key,
    required this.index,
    required this.fill,
    required this.myRating,
    required this.disabled,
    required this.reduceMotion,
    required this.onTap,
  });

  @override
  State<_RatingStar> createState() => _RatingStarState();
}

class _RatingStarState extends State<_RatingStar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _popController;
  late final Animation<double> _popScale;

  @override
  void initState() {
    super.initState();
    _popController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _popScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.0,
          end: 1.28,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 42,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.28,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 58,
      ),
    ]).animate(_popController);
  }

  @override
  void didUpdateWidget(covariant _RatingStar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool isNewPick =
        widget.myRating != oldWidget.myRating && widget.myRating != null;
    if (isNewPick &&
        widget.myRating == widget.index + 1 &&
        !widget.reduceMotion) {
      _popController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _popController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool filled = widget.fill != 'empty';
    final IconData icon = widget.fill == 'full'
        ? Icons.star_rounded
        : (widget.fill == 'half'
              ? Icons.star_half_rounded
              : Icons.star_border_rounded);

    final Widget star = Icon(
      icon,
      key: ValueKey<String>(widget.fill),
      size: 28,
      color: filled
          ? AppColors.yellowAccent
          : Colors.white.withValues(alpha: 0.24),
    );

    return Semantics(
      selected: widget.myRating == widget.index + 1,
      child: SquadPressable(
        onTap: widget.disabled ? null : widget.onTap,
        enabled: !widget.disabled,
        pressedScale: 0.86,
        semanticLabel: 'Rate ${widget.index + 1} stars',
        child: SizedBox(
          width: 48,
          height: 44,
          child: Center(
            child: AnimatedBuilder(
              animation: _popScale,
              child: AnimatedSwitcher(
                duration: widget.reduceMotion ? Duration.zero : AppMotion.fast,
                transitionBuilder: (Widget child, Animation<double> animation) {
                  return FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(scale: animation, child: child),
                  );
                },
                child: star,
              ),
              builder: (BuildContext context, Widget? child) {
                return Transform.scale(scale: _popScale.value, child: child);
              },
            ),
          ),
        ),
      ),
    );
  }
}
