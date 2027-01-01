import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/explore_engagement_service.dart';
import '../services/app_sounds.dart';
import '../services/feedback_service.dart';
import '../theme/app_theme.dart';
import '../utils/app_haptics.dart';
import 'mosaic_tile.dart';
import 'skeleton.dart';
import 'squad_button.dart';
import 'squad_dialog_shell.dart';
import 'squad_sheet.dart';
import 'tactile.dart';

class _FeedbackVisual {
  final IconData icon;
  final Color color;
  final String label;

  const _FeedbackVisual(this.icon, this.color, this.label);
}

_FeedbackVisual _visualFor(String type) {
  switch (type) {
    case 'love':
      return _FeedbackVisual(
        Icons.favorite_rounded,
        AppColors.roseSoft,
        'Love it',
      );
    case 'bug':
      return const _FeedbackVisual(
        Icons.bug_report_rounded,
        AppColors.orangeAccent,
        'Bug',
      );
    default:
      return _FeedbackVisual(
        Icons.lightbulb_rounded,
        AppColors.cyanAccent,
        'Idea',
      );
  }
}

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

String _friendlyError(Object error) {
  if (error is ArgumentError) {
    final dynamic message = error.message;
    if (message != null && message.toString().isNotEmpty) {
      return message.toString();
    }
    return 'Check your note and try again.';
  }
  if (error is StateError) return error.message.toString();
  return 'Could not save right now. Check your connection and try again.';
}

/// Compact entry in the Explore detail. Opens the Builder feedback board.
class BuilderFeedbackSection extends StatelessWidget {
  final String promoId;
  final String promoTitle;
  final String ownerUid;

  const BuilderFeedbackSection({
    super.key,
    required this.promoId,
    required this.promoTitle,
    this.ownerUid = '',
  });

  void _openSheet(BuildContext context) {
    showSquadSheet<void>(
      context: context,
      builder: (_) => _FeedbackSheet(
        promoId: promoId,
        promoTitle: promoTitle,
        ownerUid: ownerUid,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MosaicTile(
      borderRadius: AppRadii.card,
      elevation: 1,
      accent: AppColors.purpleAccent,
      mosaicVariant: 2,
      mosaicOpacity: 0.32,
      rightSideOnly: true,
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      semanticLabel: 'Open builder feedback board',
      onTap: () => _openSheet(context),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.purpleAccent.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: AppColors.purpleAccent.withValues(alpha: 0.26),
              ),
            ),
            child: Icon(
              Icons.rate_review_rounded,
              color: AppColors.purpleAccent,
              size: 17,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Builder feedback',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 1),
                Text(
                  'Love it, a bug or an idea?',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          _FeedbackCountBadge(promoId: promoId),
          const SizedBox(width: 2),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textMuted,
            size: 20,
          ),
        ],
      ),
    );
  }
}

/// Shows how many notes a project has. Hidden when there are none yet.
class _FeedbackCountBadge extends StatefulWidget {
  final String promoId;

  const _FeedbackCountBadge({required this.promoId});

  @override
  State<_FeedbackCountBadge> createState() => _FeedbackCountBadgeState();
}

class _FeedbackCountBadgeState extends State<_FeedbackCountBadge> {
  late Stream<int> _stream;

  @override
  void initState() {
    super.initState();
    _stream = FeedbackService.instance.countStream(widget.promoId);
  }

  @override
  void didUpdateWidget(covariant _FeedbackCountBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.promoId != widget.promoId) {
      _stream = FeedbackService.instance.countStream(widget.promoId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      stream: _stream,
      builder: (context, snapshot) {
        final int count = snapshot.data ?? 0;
        if (count <= 0) return const SizedBox.shrink();
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.purpleAccent.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(
              color: AppColors.purpleAccent.withValues(alpha: 0.3),
            ),
          ),
          child: Text(
            count == 1 ? '1 note' : '$count notes',
            style: TextStyle(
              color: AppColors.purpleAccent,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      },
    );
  }
}

class _FeedbackSheet extends StatefulWidget {
  final String promoId;
  final String promoTitle;
  final String ownerUid;

  const _FeedbackSheet({
    required this.promoId,
    required this.promoTitle,
    required this.ownerUid,
  });

  @override
  State<_FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends State<_FeedbackSheet> {
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _replyController = TextEditingController();
  final Map<String, bool> _voteOverrides = <String, bool>{};
  final Map<String, Future<void>> _voteChains = <String, Future<void>>{};
  final List<BuilderFeedback> _pending = <BuilderFeedback>[];
  final Set<String> _deletedIds = <String>{};
  final Map<String, FeedbackReply> _replyOverrides = <String, FeedbackReply>{};
  Stream<List<BuilderFeedback>>? _stream;
  String _type = 'love';
  String _filter = 'all';
  String? _uid;
  String _ownerUid = '';
  String _handle = 'Squad Member';
  String? _replyingTo;
  String? _error;
  String? _notice;
  String? _banner;
  bool _bannerIsError = false;
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    _resolveUid();
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _textController.dispose();
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _resolveUid() async {
    final String uid = await FeedbackService.instance.currentUid();
    if (!mounted) return;
    // Start the board at once. Owner lookup and handle load in the background.
    setState(() {
      _uid = uid;
      _stream = FeedbackService.instance.feedbackStream(widget.promoId, uid);
    });
    String owner = widget.ownerUid;
    if (owner.isEmpty) {
      owner = await FeedbackService.instance.ownerUidOf(widget.promoId);
    }
    final String handle = await ExploreEngagementService.instance.currentHandle(
      uid,
    );
    if (!mounted) return;
    setState(() {
      _ownerUid = owner;
      _handle = handle;
    });
  }

  bool get _isOwner {
    final String uid = _uid ?? '';
    return uid.isNotEmpty && _ownerUid.isNotEmpty && uid == _ownerUid;
  }

  /// Shows a short message inside the sheet, where it cannot hide behind it.
  void _toast(String message, {bool error = false}) {
    _bannerTimer?.cancel();
    if (error) {
      AppHaptics.warning();
      AppSounds.cue(AppSound.error);
    }
    if (!mounted) return;
    setState(() {
      _banner = message;
      _bannerIsError = error;
    });
    _bannerTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _banner = null);
    });
  }

  void _submit() {
    final String text = _textController.text.trim();
    if (text.length < 2) {
      setState(() => _error = 'Write a short note first.');
      return;
    }
    final String type = _type;
    final String noteId = 'pending-${DateTime.now().microsecondsSinceEpoch}';
    final int createdAt = DateTime.now().millisecondsSinceEpoch;
    _textController.clear();
    FocusScope.of(context).unfocus();
    AppSounds.cue(AppSound.success);
    setState(() {
      _error = null;
      _notice = 'Thanks. Your note is live on the board.';
      _pending.insert(
        0,
        BuilderFeedback(
          id: noteId,
          promoId: widget.promoId,
          uid: _uid ?? '',
          handle: _handle,
          type: type,
          text: text,
          createdAt: createdAt,
          votes: 0,
          myVote: false,
        ),
      );
    });
    unawaited(_commitSubmit(noteId, type, text));
  }

  Future<void> _commitSubmit(String noteId, String type, String text) async {
    try {
      await FeedbackService.instance.submit(
        promoId: widget.promoId,
        promoTitle: widget.promoTitle,
        type: type,
        text: text,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _pending.removeWhere((BuilderFeedback p) => p.id == noteId);
        if (_textController.text.trim().isEmpty) _textController.text = text;
        _notice = null;
        _error = _friendlyError(error);
      });
    }
  }

  void _vote(BuilderFeedback item) {
    if (item.id.startsWith('pending-')) return;
    final bool current = _voteOverrides[item.id] ?? item.myVote;
    final bool desired = !current;
    setState(() => _voteOverrides[item.id] = desired);
    final Future<void> previous = _voteChains[item.id] ?? Future<void>.value();
    _voteChains[item.id] = previous.then((_) async {
      try {
        await FeedbackService.instance.setVote(
          promoId: widget.promoId,
          feedbackId: item.id,
          voted: desired,
        );
      } catch (error) {
        debugPrint('SYSLOG: Feedback vote failed: $error');
        if (!mounted) return;
        if (_voteOverrides[item.id] == desired) {
          setState(() => _voteOverrides.remove(item.id));
        }
        _toast('Could not save your vote. Try again.', error: true);
      }
    });
  }

  Future<void> _sendReply(BuilderFeedback item) async {
    final String text = _replyController.text.trim();
    if (text.isEmpty) return;
    final FeedbackReply optimisticReply = FeedbackReply(
      text: text,
      byHandle: _handle,
      byUid: _uid ?? '',
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    _replyController.clear();
    setState(() {
      _replyOverrides[item.id] = optimisticReply;
      _replyingTo = null;
    });
    try {
      await FeedbackService.instance.reply(
        promoId: widget.promoId,
        feedbackId: item.id,
        text: text,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _replyOverrides.remove(item.id);
        _replyingTo = item.id;
        _replyController.text = text;
      });
      _toast(_friendlyError(error), error: true);
    }
  }

  Future<void> _confirmDelete(BuilderFeedback item) async {
    final bool? remove = await showSquadDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final TextTheme textTheme = Theme.of(dialogContext).textTheme;
        return SquadDialogShell(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'DELETE NOTE',
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.coralAccent,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Delete your note?',
                style: textTheme.headlineSmall?.copyWith(fontSize: 20),
              ),
              const SizedBox(height: 8),
              Text(
                'It will leave the builder feedback board for everyone.',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                  height: 1.42,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: SquadSecondaryButton(
                      label: 'Keep it',
                      height: 46,
                      onPressed: () => Navigator.pop(dialogContext, false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SquadPrimaryButton(
                      label: 'Delete',
                      height: 46,
                      onPressed: () => Navigator.pop(dialogContext, true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
    if (remove != true || !mounted) return;
    setState(() {
      _deletedIds.add(item.id);
      _voteOverrides.remove(item.id);
      _replyOverrides.remove(item.id);
    });
    _toast('Note deleted.');
    try {
      await FeedbackService.instance.deleteFeedback(
        promoId: widget.promoId,
        feedbackId: item.id,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _deletedIds.remove(item.id));
      _toast(_friendlyError(error), error: true);
    }
  }

  String _hintForType() {
    switch (_type) {
      case 'love':
        return 'What did you like most?';
      case 'bug':
        return 'What went wrong? One line is enough.';
      default:
        return 'What would make it better?';
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Size screen = MediaQuery.sizeOf(context);
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final double available =
        screen.height - keyboard - MediaQuery.paddingOf(context).top - 20;
    final double sheetHeight = math.min(
      screen.height * 0.86,
      math.max(300.0, available),
    );
    final bool isOwner = _isOwner;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: SizedBox(
            height: sheetHeight,
            child: MosaicTile(
              borderRadius: AppRadii.sheet,
              accent: AppColors.purpleAccent,
              baseColor: AppColors.cardSurface,
              elevation: 3,
              mosaicVariant: 6,
              mosaicOpacity: 0.6,
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 9),
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 10, 4),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.purpleAccent.withValues(
                              alpha: 0.14,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.purpleAccent.withValues(
                                alpha: 0.28,
                              ),
                            ),
                          ),
                          child: Icon(
                            Icons.rate_review_rounded,
                            color: AppColors.purpleAccent,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'BUILDER FEEDBACK',
                                style: textTheme.labelMedium?.copyWith(
                                  color: AppColors.purpleAccent,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.4,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Feedback for ${widget.promoTitle}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleMedium?.copyWith(
                                  color: AppColors.textPrimary,
                                  fontSize: 15.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        SquadIconButton(
                          icon: Icons.close_rounded,
                          tooltip: 'Close',
                          size: 40,
                          iconSize: 18,
                          onPressed: () => Navigator.of(context).maybePop(),
                          background: Colors.white.withValues(alpha: 0.07),
                          borderColor: AppColors.glassBorder,
                        ),
                      ],
                    ),
                  ),
                  if (_banner != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color:
                              (_bannerIsError
                                      ? AppColors.coralAccent
                                      : AppColors.mintAccent)
                                  .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color:
                                (_bannerIsError
                                        ? AppColors.coralAccent
                                        : AppColors.mintAccent)
                                    .withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          _banner!,
                          style: TextStyle(
                            color: _bannerIsError
                                ? AppColors.coralAccent
                                : AppColors.mintAccent,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.zero,
                      physics: const BouncingScrollPhysics(),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Love it, found a bug, or have an idea? Tell the builder.',
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                  height: 1.38,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  for (final String type
                                      in FeedbackService.types) ...[
                                    if (type != FeedbackService.types.first)
                                      const SizedBox(width: 6),
                                    Expanded(
                                      child: _TypeChip(
                                        type: type,
                                        selected: _type == type,
                                        onTap: () =>
                                            setState(() => _type = type),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _textController,
                                maxLength: FeedbackService.maxText,
                                onChanged: (_) {
                                  if (_error != null) {
                                    setState(() => _error = null);
                                  }
                                },
                                minLines: 1,
                                maxLines: 3,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: InputDecoration(
                                  hintText: _hintForType(),
                                  counterText: '',
                                ),
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  _error!,
                                  style: const TextStyle(
                                    color: AppColors.coralAccent,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              SquadPrimaryButton(
                                label: 'Send feedback',
                                icon: Icons.send_rounded,
                                height: 44,
                                onPressed: _submit,
                              ),
                              if (_notice != null) ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.check_circle_rounded,
                                      color: AppColors.mintAccent,
                                      size: 14,
                                    ),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: Text(
                                        _notice!,
                                        style: TextStyle(
                                          color: AppColors.mintAccent,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        Divider(
                          height: 1,
                          color: Colors.white.withValues(alpha: 0.07),
                        ),
                        _buildList(isOwner),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _listSkeleton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        children: List<Widget>.generate(
          3,
          (int i) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: MosaicTile(
              borderRadius: AppRadii.cardSmall,
              elevation: 0,
              baseColor: AppColors.navySurface.withValues(alpha: 0.62),
              enableMosaic: false,
              showHighlight: false,
              padding: const EdgeInsets.all(12),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SquadSkeleton(width: 52, height: 16, borderRadius: 8),
                      SizedBox(width: 8),
                      SquadSkeleton(width: 70, height: 10, borderRadius: 5),
                    ],
                  ),
                  SizedBox(height: 10),
                  SquadSkeleton(
                    width: double.infinity,
                    height: 10,
                    borderRadius: 5,
                  ),
                  SizedBox(height: 6),
                  SquadSkeleton(width: 180, height: 10, borderRadius: 5),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList(bool isOwner) {
    final Stream<List<BuilderFeedback>>? stream = _stream;
    if (stream == null) return _listSkeleton();
    return StreamBuilder<List<BuilderFeedback>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError && !snapshot.hasData) {
          return _listMessage(
            icon: Icons.cloud_off_rounded,
            title: 'Could not load feedback',
            body: 'Check your connection and try again.',
            actionLabel: 'Try again',
            onAction: () {
              setState(() {
                _stream = FeedbackService.instance.feedbackStream(
                  widget.promoId,
                  _uid ?? '',
                );
              });
            },
          );
        }
        if (!snapshot.hasData) return _listSkeleton();
        final List<BuilderFeedback> raw = snapshot.data!;
        // Local notes that Firebase has not echoed back yet, minus deleted ones.
        final List<BuilderFeedback> pending = _pending
            .where(
              (BuilderFeedback p) => !raw.any(
                (BuilderFeedback i) =>
                    i.type == p.type &&
                    i.text == p.text &&
                    (p.uid.isEmpty || i.uid == p.uid),
              ),
            )
            .toList();
        final List<BuilderFeedback> items = <BuilderFeedback>[
          ...pending,
          ...raw.where((BuilderFeedback i) => !_deletedIds.contains(i.id)),
        ];
        if (items.isEmpty) {
          return _listMessage(
            icon: Icons.rate_review_outlined,
            title: 'No feedback yet',
            body:
                'Be the first to help this builder. Write a short note below and tap Send feedback.',
          );
        }
        final int loveCount = items
            .where((BuilderFeedback i) => i.type == 'love')
            .length;
        final int bugCount = items
            .where((BuilderFeedback i) => i.type == 'bug')
            .length;
        final int ideaCount = items
            .where((BuilderFeedback i) => i.type == 'idea')
            .length;
        final List<BuilderFeedback> visible = _filter == 'all'
            ? items
            : items.where((BuilderFeedback i) => i.type == _filter).toList();
        final String emptyText = _filter == 'love'
            ? 'No love notes yet. Switch to All to see every note.'
            : (_filter == 'bug'
                  ? 'No bug reports yet. Switch to All to see every note.'
                  : 'No ideas yet. Switch to All to see every note.');
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'All',
                      count: items.length,
                      color: AppColors.purpleAccent,
                      selected: _filter == 'all',
                      onTap: () => setState(() => _filter = 'all'),
                    ),
                    const SizedBox(width: 6),
                    _FilterChip(
                      label: 'Love it',
                      count: loveCount,
                      color: AppColors.roseSoft,
                      selected: _filter == 'love',
                      onTap: () => setState(() => _filter = 'love'),
                    ),
                    const SizedBox(width: 6),
                    _FilterChip(
                      label: 'Bug',
                      count: bugCount,
                      color: AppColors.orangeAccent,
                      selected: _filter == 'bug',
                      onTap: () => setState(() => _filter = 'bug'),
                    ),
                    const SizedBox(width: 6),
                    _FilterChip(
                      label: 'Idea',
                      count: ideaCount,
                      color: AppColors.cyanAccent,
                      selected: _filter == 'idea',
                      onTap: () => setState(() => _filter = 'idea'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    emptyText,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                )
              else
                for (final BuilderFeedback item in visible)
                  _buildItem(item, isOwner),
            ],
          ),
        );
      },
    );
  }

  Widget _listMessage({
    required IconData icon,
    required String title,
    required String body,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.textMuted, size: 28),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: textTheme.titleSmall?.copyWith(
              color: AppColors.textPrimary,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            body,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
              fontSize: 11.8,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 6),
            TextButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ],
      ),
    );
  }

  Widget _buildItem(BuilderFeedback item, bool isOwner) {
    final bool reduce = AppMotion.reduceMotion(context);
    final _FeedbackVisual visual = _visualFor(item.type);
    final bool voted = _voteOverrides[item.id] ?? item.myVote;
    final int votes =
        item.votes + (voted == item.myVote ? 0 : (voted ? 1 : -1));
    final FeedbackReply? overrideReply = _replyOverrides[item.id];
    final FeedbackReply? reply =
        overrideReply != null && overrideReply.text != item.reply?.text
        ? overrideReply
        : item.reply;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MosaicTile(
        borderRadius: AppRadii.cardSmall,
        elevation: 0,
        baseColor: AppColors.navySurface.withValues(alpha: 0.72),
        accent: visual.color,
        mosaicVariant: item.id.hashCode.abs() % 8,
        mosaicOpacity: 0.3,
        showHighlight: false,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: visual.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(
                      color: visual.color.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(visual.icon, size: 11, color: visual.color),
                      const SizedBox(width: 4),
                      Text(
                        visual.label,
                        style: TextStyle(
                          color: visual.color,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '@${item.handle}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  _timeAgo(item.createdAt),
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              item.text,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                TactilePressable(
                  onTap: () => _vote(item),
                  spec: TactileSpec.soft,
                  selected: voted,
                  semanticLabel: voted
                      ? 'Remove your vote'
                      : 'Vote for this feedback',
                  excludeSemantics: true,
                  child: AnimatedContainer(
                    duration: reduce ? Duration.zero : AppMotion.fast,
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: voted
                          ? AppColors.cyanAccent.withValues(alpha: 0.16)
                          : Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      border: Border.all(
                        color: voted
                            ? AppColors.cyanAccent.withValues(alpha: 0.5)
                            : Colors.white.withValues(alpha: 0.1),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.arrow_upward_rounded,
                          size: 13,
                          color: voted
                              ? AppColors.cyanAccent
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$votes',
                          style: TextStyle(
                            color: voted
                                ? AppColors.cyanAccent
                                : AppColors.textSecondary,
                            fontSize: 11.3,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                if (_uid != null &&
                    item.uid == _uid &&
                    !item.id.startsWith('pending-'))
                  TactilePressable(
                    onTap: () => _confirmDelete(item),
                    spec: TactileSpec.subtle,
                    hapticType: TactileHaptic.selection,
                    semanticLabel: 'Delete feedback',
                    excludeSemantics: true,
                    child: const Padding(
                      padding: EdgeInsets.fromLTRB(4, 6, 8, 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            size: 14,
                            color: AppColors.textMuted,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Delete',
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 11.3,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (isOwner)
                  TactilePressable(
                    onTap: () {
                      setState(() {
                        _replyingTo = _replyingTo == item.id ? null : item.id;
                        _replyController.clear();
                      });
                    },
                    spec: TactileSpec.subtle,
                    semanticLabel: reply == null ? 'Reply' : 'Edit reply',
                    excludeSemantics: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.reply_rounded,
                            size: 14,
                            color: AppColors.iceCyan,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            reply == null ? 'Reply' : 'Edit reply',
                            style: TextStyle(
                              color: AppColors.iceCyan,
                              fontSize: 11.3,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            if (reply != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.cyanAccent.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.cyanAccent.withValues(alpha: 0.2),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.subdirectory_arrow_right_rounded,
                          size: 13,
                          color: AppColors.iceCyan,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Builder reply',
                            style: TextStyle(
                              color: AppColors.iceCyan,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          _timeAgo(reply.createdAt),
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      reply.text,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.3,
                        height: 1.38,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (isOwner && _replyingTo == item.id) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _replyController,
                      maxLength: FeedbackService.maxText,
                      maxLines: 2,
                      minLines: 1,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.5,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Write a short reply...',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SquadIconButton(
                    icon: Icons.send_rounded,
                    tooltip: 'Send reply',
                    size: 42,
                    iconSize: 17,
                    iconColor: AppColors.onAccent,
                    background: AppColors.cyanAccent,
                    borderColor: Colors.transparent,
                    onPressed: () => _sendReply(item),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.count,
    required this.color,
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
      child: AnimatedContainer(
        duration: reduce ? Duration.zero : AppMotion.fast,
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(
            color: selected
                ? color.withValues(alpha: 0.5)
                : Colors.white.withValues(alpha: 0.09),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: selected
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontSize: 11.8,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              '$count',
              style: TextStyle(
                color: selected ? color : AppColors.textMuted,
                fontSize: 11.3,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  final String type;
  final bool selected;
  final VoidCallback? onTap;

  const _TypeChip({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final _FeedbackVisual visual = _visualFor(type);
    final bool reduce = AppMotion.reduceMotion(context);
    return TactilePressable(
      onTap: onTap,
      enabled: onTap != null,
      spec: TactileSpec.soft,
      selected: selected,
      semanticLabel: visual.label,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: reduce ? Duration.zero : AppMotion.fast,
        curve: Curves.easeOutCubic,
        height: 40,
        decoration: BoxDecoration(
          color: selected
              ? visual.color.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(AppRadii.chip),
          border: Border.all(
            color: selected
                ? visual.color.withValues(alpha: 0.55)
                : Colors.white.withValues(alpha: 0.09),
          ),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  visual.icon,
                  size: 14,
                  color: selected ? visual.color : AppColors.textSecondary,
                ),
                const SizedBox(width: 5),
                Text(
                  visual.label,
                  style: TextStyle(
                    color: selected
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                    fontSize: 11.8,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
