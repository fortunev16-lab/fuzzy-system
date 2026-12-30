import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_sounds.dart';
import '../services/explore_engagement_service.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import '../utils/app_haptics.dart';
import 'mosaic_tile.dart';
import 'pressable_scale.dart';
import 'skeleton.dart';
import 'squad_button.dart';

const List<List<Color>> _avatarGradients = [
  [Color(0xFF2DD4E8), Color(0xFF2563EB)],
  [Color(0xFF9B7BFF), Color(0xFFEC4899)],
  [Color(0xFFFBBF24), Color(0xFFF97316)],
  [Color(0xFF2DD4BF), Color(0xFF16A34A)],
];

String _timeAgo(int millis) {
  if (millis <= 0) return 'Just now';
  final DateTime date = DateTime.fromMillisecondsSinceEpoch(millis);
  final Duration diff = DateTime.now().difference(date);
  if (diff.isNegative || diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return '${date.day}/${date.month}/${date.year}';
}

/// Comments header, live list, empty state and error state for one spotlight.
/// Keeps the existing real-time comments stream from Firebase.
class ExploreCommentsList extends StatefulWidget {
  final String promoId;

  const ExploreCommentsList({super.key, required this.promoId});

  @override
  State<ExploreCommentsList> createState() => _ExploreCommentsListState();
}

class _ExploreCommentsListState extends State<ExploreCommentsList> {
  StreamSubscription<List<ExploreComment>>? _commentsSub;
  ValueNotifier<List<ExploreComment>>? _optimistic;
  List<ExploreComment>? _comments;
  int? _cachedCount;
  bool _failed = false;

  String get _promoId => widget.promoId.trim();

  @override
  void initState() {
    super.initState();
    _bindOptimistic();
    _loadCachedCount();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant ExploreCommentsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.promoId != widget.promoId) {
      _comments = null;
      _cachedCount = null;
      _failed = false;
      _bindOptimistic();
      _loadCachedCount();
      _subscribe();
    }
  }

  void _bindOptimistic() {
    _optimistic?.removeListener(_onOptimisticChanged);
    _optimistic = null;
    if (_promoId.isEmpty) return;
    _optimistic = ExploreEngagementService.instance.optimisticComments(
      _promoId,
    );
    _optimistic!.addListener(_onOptimisticChanged);
  }

  void _onOptimisticChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadCachedCount() async {
    final int? cached = await ExploreEngagementService.instance
        .cachedCommentCount(_promoId);
    if (!mounted || cached == null) return;
    setState(() => _cachedCount = cached);
  }

  void _subscribe() {
    _commentsSub?.cancel();
    _commentsSub = null;
    if (_promoId.isEmpty) return;
    _commentsSub = ExploreEngagementService.instance
        .commentsStream(_promoId)
        .listen(
          (List<ExploreComment> comments) {
            if (!mounted) return;
            setState(() {
              _comments = comments;
              _failed = false;
            });
          },
          onError: (Object error) {
            debugPrint('SYSLOG: Comments stream failed: $error');
            if (!mounted) return;
            setState(() => _failed = true);
          },
        );
  }

  void _retry() {
    setState(() {
      _failed = false;
      _comments = null;
      _subscribe();
    });
  }

  @override
  void dispose() {
    _optimistic?.removeListener(_onOptimisticChanged);
    _commentsSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<ExploreComment> base = _comments ?? const <ExploreComment>[];
    final List<ExploreComment> pending =
        _optimistic?.value ?? const <ExploreComment>[];
    final Set<String> baseIds = base.map((ExploreComment c) => c.id).toSet();
    final List<ExploreComment> extra = pending
        .where((ExploreComment c) => !baseIds.contains(c.id))
        .toList();
    final List<ExploreComment>? comments = (_comments == null && extra.isEmpty)
        ? null
        : (<ExploreComment>[...extra, ...base]..sort(
            (ExploreComment a, ExploreComment b) =>
                b.createdAt.compareTo(a.createdAt),
          ));
    final int? count = comments?.length ?? _cachedCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 3,
              height: 16,
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(AppRadii.pill),
              ),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Comments',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppFonts.display,
                  color: AppColors.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.cyanAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(
                    color: AppColors.cyanAccent.withValues(alpha: 0.24),
                  ),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontFamily: AppFonts.body,
                    color: AppColors.cyanAccent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (_failed && comments == null)
          _ErrorState(onRetry: _retry)
        else if (comments == null)
          const _LoadingState()
        else if (comments.isEmpty)
          const _EmptyState()
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: List<Widget>.generate(
              comments.length,
              (int index) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ExploreCommentCard(
                  key: ValueKey<String>(comments[index].id),
                  comment: comments[index],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// One comment card with author, timestamp and body. It fades and slides in
/// once when mounted, so new comments appear smoothly as the view settles.
class ExploreCommentCard extends StatefulWidget {
  final ExploreComment comment;

  const ExploreCommentCard({super.key, required this.comment});

  @override
  State<ExploreCommentCard> createState() => _ExploreCommentCardState();
}

class _ExploreCommentCardState extends State<ExploreCommentCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    final CurvedAnimation curved = CurvedAnimation(
      parent: _controller,
      curve: AppMotion.easeOut,
    );
    _fade = curved;
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.10),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.reduceMotion(context)) {
      _controller.value = 1.0;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ExploreComment comment = widget.comment;
    final String handle = comment.handle.trim().isEmpty
        ? 'Squad Member'
        : comment.handle.trim();
    final String initial = handle[0].toUpperCase();
    final List<Color> avatarColors =
        _avatarGradients[handle.hashCode.abs() % _avatarGradients.length];

    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: MosaicTile(
          padding: const EdgeInsets.all(12),
          borderRadius: 18,
          elevation: 0,
          enableMosaic: false,
          accent: AppColors.purpleAccent,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: avatarColors,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: avatarColors.first.withValues(alpha: 0.28),
                      blurRadius: 12,
                      spreadRadius: -4,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontFamily: AppFonts.display,
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            handle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: AppFonts.body,
                              color: AppColors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _timeAgo(comment.createdAt),
                          maxLines: 1,
                          style: const TextStyle(
                            fontFamily: AppFonts.body,
                            color: AppColors.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      comment.text,
                      style: const TextStyle(
                        fontFamily: AppFonts.body,
                        color: Color(0xFFCBD5E1),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fixed bottom comment input. Posts through the existing engagement service
/// and shows inline errors with a SnackBar confirmation on success.
class ExploreCommentComposer extends StatefulWidget {
  final String promoId;
  final FocusNode focusNode;
  final double horizontalPadding;

  const ExploreCommentComposer({
    super.key,
    required this.promoId,
    required this.focusNode,
    required this.horizontalPadding,
  });

  @override
  State<ExploreCommentComposer> createState() => _ExploreCommentComposerState();
}

class _ExploreCommentComposerState extends State<ExploreCommentComposer> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (_error != null && mounted) {
      setState(() => _error = null);
    }
  }

  void _submit() {
    final String text = _controller.text.trim();
    if (text.isEmpty) return;
    if (text.length > ExploreEngagementService.maxCommentLength) {
      setState(() => _error = 'Comment is too long.');
      return;
    }
    // Clear the box and show the comment at once; Firebase follows.
    _controller.clear();
    widget.focusNode.unfocus();
    setState(() => _error = null);
    unawaited(_send(text));
  }

  Future<void> _send(String text) async {
    try {
      await ExploreEngagementService.instance.addComment(widget.promoId, text);
      AppSounds.cue(AppSound.success);
    } catch (error) {
      debugPrint('SYSLOG: Comment post failed: $error');
      AppHaptics.warning();
      AppSounds.cue(AppSound.error);
      if (!mounted) return;
      if (_controller.text.trim().isEmpty) _controller.text = text;
      setState(() {
        _error =
            'Could not post your comment. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.deepNavy.withValues(alpha: 0.96),
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            widget.horizontalPadding,
            10,
            widget.horizontalPadding,
            10,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_error != null) ...[
                Text(
                  _error!,
                  style: const TextStyle(
                    fontFamily: AppFonts.body,
                    color: AppColors.danger,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: widget.focusNode,
                      minLines: 1,
                      maxLines: 3,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(
                          ExploreEngagementService.maxCommentLength,
                        ),
                      ],
                      style: const TextStyle(
                        fontFamily: AppFonts.body,
                        color: AppColors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        hintText: 'Add a comment...',
                        hintStyle: const TextStyle(
                          fontFamily: AppFonts.body,
                          color: AppColors.textMuted,
                          fontSize: 13.5,
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: AppColors.navySurface.withValues(alpha: 0.9),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: AppColors.borderSubtle,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.10),
                          ),
                        ),
                        disabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: AppColors.borderSubtle,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: AppColors.cyanAccent.withValues(alpha: 0.7),
                            width: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _controller,
                    builder: (BuildContext context, TextEditingValue value, _) {
                      final bool canSend = value.text.trim().isNotEmpty;
                      return SquadIconButton(
                        icon: Icons.arrow_upward_rounded,
                        onPressed: canSend ? _submit : null,
                        tooltip: 'Send comment',
                        size: 46,
                        iconSize: 18,
                        iconColor: canSend
                            ? AppColors.onAccent
                            : AppColors.textMuted,
                        background: canSend
                            ? AppColors.cyanAccent
                            : AppColors.surfaceRaised,
                        borderColor: canSend
                            ? Colors.transparent
                            : AppColors.glassBorder,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List<Widget>.generate(
        3,
        (int index) => Padding(
          padding: EdgeInsets.only(bottom: index == 2 ? 0 : 10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.navySurface.withValues(alpha: 0.60),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: const Row(
              children: [
                SquadSkeleton(width: 38, height: 38, shape: BoxShape.circle),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SquadSkeleton(width: 110, height: 11, borderRadius: 5),
                      SizedBox(height: 8),
                      SquadSkeleton(
                        width: double.infinity,
                        height: 10,
                        borderRadius: 5,
                      ),
                    ],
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

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
      decoration: BoxDecoration(
        color: AppColors.navySurface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            color: AppColors.textMuted,
            size: 24,
          ),
          const SizedBox(height: 8),
          const Text(
            'Comments could not load.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppFonts.body,
              color: AppColors.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.card),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF141F33), Color(0xFF0D1524)],
        ),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.cyanAccent.withValues(alpha: 0.10),
              border: Border.all(
                color: AppColors.cyanAccent.withValues(alpha: 0.24),
              ),
            ),
            child: Icon(
              Icons.forum_rounded,
              color: AppColors.cyanAccent,
              size: 22,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'No comments yet',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppFonts.display,
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Be the first to comment. Write a note in the box below.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppFonts.body,
              color: AppColors.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

/// Small glass icon button used in the detail header.
class ExploreGlassIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const ExploreGlassIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SquadPressable(
      onTap: onTap,
      semanticLabel: tooltip,
      pressedScale: 0.92,
      child: Tooltip(
        message: tooltip,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: 0.38),
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}
