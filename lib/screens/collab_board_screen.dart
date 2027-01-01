import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_sounds.dart';
import '../services/collab_service.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import '../utils/app_haptics.dart';
import '../utils/url_utils.dart';
import '../widgets/glass_mosaic_texture.dart';
import '../widgets/mosaic_tile.dart';
import '../widgets/skeleton.dart';
import '../widgets/sliding_background.dart';
import '../widgets/squad_button.dart';
import '../widgets/squad_dialog_shell.dart';
import '../widgets/squad_sheet.dart';
import '../widgets/tactile.dart';

class _RoleStyle {
  final Color color;
  final IconData icon;

  const _RoleStyle(this.color, this.icon);
}

_RoleStyle _roleStyle(String role) {
  switch (role) {
    case 'Designer':
      return _RoleStyle(AppColors.purpleAccent, Icons.brush_rounded);
    case 'Developer':
      return _RoleStyle(AppColors.cyanAccent, Icons.code_rounded);
    case 'Tester':
      return const _RoleStyle(AppColors.orangeAccent, Icons.bug_report_rounded);
    case 'Marketer':
      return _RoleStyle(AppColors.roseSoft, Icons.campaign_rounded);
    case 'Co-builder':
      return _RoleStyle(AppColors.mintAccent, Icons.handshake_rounded);
    default:
      return const _RoleStyle(AppColors.goldAccent, Icons.extension_rounded);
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

String _initialOf(String value) {
  final String clean = value.trim();
  if (clean.isEmpty) return '?';
  return clean.substring(0, 1).toUpperCase();
}

String _friendlyCollabError(Object error) {
  if (error is ArgumentError) {
    final dynamic message = error.message;
    if (message != null && message.toString().isNotEmpty) {
      return message.toString();
    }
    return 'Check your details and try again.';
  }
  if (error is StateError) return error.message.toString();
  return 'Could not reach the server. Check your connection and try again.';
}

/// Collab board: builders post what they need, members offer a hand.
class CollabBoardScreen extends StatefulWidget {
  const CollabBoardScreen({super.key});

  @override
  State<CollabBoardScreen> createState() => _CollabBoardScreenState();
}

class _CollabBoardScreenState extends State<CollabBoardScreen> {
  String? _uid;
  Stream<List<CollabPost>>? _stream;
  String _filter = 'All';
  String _handle = 'Squad Member';
  final Map<String, bool> _interestOverrides = <String, bool>{};
  final Map<String, bool> _openOverrides = <String, bool>{};
  final Map<String, Future<void>> _interestChains = <String, Future<void>>{};
  final List<CollabPost> _pendingPosts = <CollabPost>[];
  // One controller per filter so the cross-fade never shares a controller
  // between the outgoing and incoming list.
  final Map<String, ScrollController> _listControllers =
      <String, ScrollController>{};
  final Map<String, GlobalKey> _roleKeys = <String, GlobalKey>{};

  ScrollController _listControllerFor(String filter) {
    return _listControllers.putIfAbsent(filter, () => ScrollController());
  }

  @override
  void initState() {
    super.initState();
    _resolveUid();
  }

  @override
  void dispose() {
    for (final ScrollController controller in _listControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Select a role chip and bring it fully into view.
  void _selectRole(String role) {
    setState(() => _filter = role);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? ctx = _roleKeys[role]?.currentContext;
      if (ctx == null || !mounted) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.5,
        duration:
            AppMotion.reduceMotion(context) ? Duration.zero : AppMotion.medium,
        curve: AppMotion.easeOut,
      );
    });
  }

  Future<void> _resolveUid() async {
    final String uid = await CollabService.instance.currentUid();
    if (!mounted) return;
    setState(() {
      _uid = uid;
      _stream = CollabService.instance.openPostsStream(uid);
    });
    unawaited(
      CollabService.instance.currentHandle().then((String handle) {
        if (mounted) setState(() => _handle = handle);
      }),
    );
  }

  void _reload() {
    setState(() {
      _stream = CollabService.instance.openPostsStream(_uid ?? '');
    });
  }

  void _toast(String message, {bool error = false}) {
    if (error) {
      AppHaptics.warning();
      AppSounds.cue(AppSound.error);
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openCompose() async {
    if (_uid == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final _NewCollabPost? draft = await showSquadDialog<_NewCollabPost>(
      context: context,
      builder: (_) => const _CollabComposeDialog(),
    );
    if (draft == null || !mounted) return;
    final CollabPost optimistic = CollabPost(
      id: 'pending-${draft.createdAt}',
      uid: _uid ?? '',
      handle: _handle,
      title: draft.title,
      need: draft.need,
      details: draft.details,
      contact: draft.contact,
      createdAt: draft.createdAt,
      open: true,
      interests: 0,
      iAmInterested: false,
    );
    setState(() => _pendingPosts.insert(0, optimistic));
    unawaited(_commitPost(optimistic.id, draft));
  }

  Future<void> _commitPost(String pendingId, _NewCollabPost draft) async {
    try {
      await CollabService.instance.createPost(
        title: draft.title,
        need: draft.need,
        details: draft.details,
        contact: draft.contact,
        createdAt: draft.createdAt,
      );
      AppSounds.cue(AppSound.success);
    } catch (error) {
      debugPrint('SYSLOG: Collab post failed: $error');
      if (!mounted) return;
      setState(
        () => _pendingPosts.removeWhere(
          (CollabPost post) => post.id == pendingId,
        ),
      );
      _toast(_friendlyCollabError(error), error: true);
    }
  }

  void _toggleInterest(CollabPost post) {
    final bool current = _interestOverrides[post.id] ?? post.iAmInterested;
    final bool desired = !current;
    setState(() => _interestOverrides[post.id] = desired);
    final Future<void> previous =
        _interestChains[post.id] ?? Future<void>.value();
    _interestChains[post.id] = previous.then((_) async {
      try {
        await CollabService.instance.setInterest(post.id, desired);
      } catch (error) {
        debugPrint('SYSLOG: Collab interest failed: $error');
        if (!mounted) return;
        if (_interestOverrides[post.id] == desired) {
          setState(() => _interestOverrides.remove(post.id));
        }
        _toast('Could not save that. Try again.', error: true);
      }
    });
  }

  /// Close at once and offer Undo in the snackbar. No confirm dialog.
  void _closePost(CollabPost post) {
    if (!mounted) return;
    setState(() => _openOverrides[post.id] = false);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Post closed.'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (!mounted) return;
              setState(() => _openOverrides[post.id] = true);
              unawaited(_commitOpen(post, true));
            },
          ),
        ),
      );
    unawaited(_commitOpen(post, false, keepClosedOnError: false));
  }

  void _reopenPost(CollabPost post) {
    setState(() => _openOverrides[post.id] = true);
    unawaited(_commitOpen(post, true));
  }

  void _openPostDetail(CollabPost post) {
    FocusManager.instance.primaryFocus?.unfocus();
    final bool mine = _uid != null && post.uid == _uid;
    final bool liveOpen = _openOverrides[post.id] ?? post.open;
    final bool interested = _interestOverrides[post.id] ?? post.iAmInterested;
    showSquadSheet<void>(
      context: context,
      builder: (_) => _CollabPostSheet(
        post: post,
        mine: mine,
        liveOpen: liveOpen,
        initiallyInterested: interested,
        onToggleInterest: () {
          _toggleInterest(post);
        },
        onOpenContact: () => _openContact(post.contact),
      ),
    );
  }

  Future<void> _commitOpen(
    CollabPost post,
    bool open, {
    bool keepClosedOnError = false,
  }) async {
    try {
      if (open) {
        await CollabService.instance.reopenPost(post.id);
      } else {
        await CollabService.instance.closePost(post.id);
      }
    } catch (error) {
      debugPrint('SYSLOG: Collab open/close failed: $error');
      if (!mounted) return;
      if (!keepClosedOnError) {
        setState(() => _openOverrides.remove(post.id));
      }
      _toast(_friendlyCollabError(error), error: true);
    }
  }

  Future<void> _openContact(String contact) async {
    final String clean = contact.trim();
    if (clean.isEmpty) return;
    if (clean.contains('@') && !clean.startsWith('http')) {
      await launchSquadURL(
        createMailtoUri(
          recipient: clean,
          subject: 'My Squad collab',
          body: 'Hi! I saw your Collab board post on My Squad and I can help.',
        ).toString(),
      );
      return;
    }
    final bool looksLikeLink = clean.startsWith('http://') ||
        clean.startsWith('https://') ||
        RegExp(r'^[\w-]+(\.[\w-]+)+(/\S*)?$').hasMatch(clean);
    if (looksLikeLink) {
      await launchSquadURL(clean);
      return;
    }
    await Clipboard.setData(ClipboardData(text: clean));
    if (!mounted) return;
    _toast('Contact copied: $clean');
    AppHaptics.success();
    AppSounds.cue(AppSound.success);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.bgDeep,
      // Same artwork, veil and glow as every other screen in the app.
      body: SlidingBackground(
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: GlassMosaicOverlay(
                  variant: 4,
                  opacityMultiplier: 0.26,
                  density: 0.55,
                ),
              ),
            ),
            SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            SquadIconButton(
                              icon: Icons.arrow_back_rounded,
                              tooltip: 'Back',
                              onPressed: () => Navigator.of(context).maybePop(),
                              background: AppColors.surfaceRaised.withValues(
                                alpha: 0.72,
                              ),
                              borderColor: AppColors.glassBorder,
                            ),
                            const Spacer(),
                            SquadPrimaryButton(
                              label: 'New post',
                              icon: Icons.add_rounded,
                              expand: false,
                              height: 42,
                              borderRadius: AppRadii.pill,
                              onPressed: _uid == null ? null : _openCompose,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'BUILDERS',
                          style: textTheme.labelMedium?.copyWith(
                            color: AppColors.purpleAccent,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.6,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text('Collab board', style: textTheme.headlineLarge),
                        const SizedBox(height: 4),
                        Text(
                          'Find a teammate or offer a skill. Keep it simple and kind.',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildFilters(),
                  const SizedBox(height: 8),
                  Expanded(child: _buildList()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    const List<String> scopes = <String>['All', 'My posts'];
    final List<String> roles = CollabService.roles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Scope: All or My posts, in a compact segmented row.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AppColors.navySurface.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(AppRadii.pill),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final String scope in scopes)
                  _ScopeSegment(
                    label: scope,
                    selected: _filter == scope,
                    onTap: () => setState(() => _filter = scope),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Roles: one horizontal row with a soft edge fade.
        ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (Rect bounds) {
            return const LinearGradient(
              colors: [
                Colors.transparent,
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
              stops: [0.0, 0.025, 0.95, 1.0],
            ).createShader(bounds);
          },
          child: SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              physics: const BouncingScrollPhysics(),
              itemCount: roles.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final String role = roles[index];
                return KeyedSubtree(
                  key: _roleKeys.putIfAbsent(role, () => GlobalKey()),
                  child: _RoleChip(
                    label: role,
                    selected: _filter == role,
                    style: _roleStyle(role),
                    onTap: () => _selectRole(role),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildList() {
    final Stream<List<CollabPost>>? stream = _stream;
    if (stream == null) {
      return Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: AppColors.cyanAccent,
          ),
        ),
      );
    }
    return StreamBuilder<List<CollabPost>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError && !snapshot.hasData) {
          return _boardSwitch(
            _messageState(
              key: const ValueKey<String>('board-error'),
              icon: Icons.cloud_off_rounded,
              title: 'Could not load the board',
              body: 'Check your connection and try again.',
              actionLabel: 'Try again',
              onAction: _reload,
            ),
          );
        }
        if (!snapshot.hasData) {
          return _boardSwitch(_buildListSkeleton());
        }
        final List<CollabPost> raw = snapshot.data!;
        final List<CollabPost> pendingUnmatched = _pendingPosts
            .where(
              (CollabPost p) => !raw.any(
                (CollabPost i) =>
                    i.uid == p.uid &&
                    i.title == p.title &&
                    i.need == p.need &&
                    i.createdAt == p.createdAt,
              ),
            )
            .toList();
        // Pending posts are newest and raw is already newest first.
        final List<CollabPost> all = <CollabPost>[...pendingUnmatched, ...raw];
        final List<CollabPost> posts;
        if (_filter == 'All') {
          posts = all;
        } else if (_filter == 'My posts') {
          posts = all
              .where((CollabPost post) => _uid != null && post.uid == _uid)
              .toList();
        } else {
          posts = all.where((CollabPost post) => post.need == _filter).toList();
        }
        if (posts.isEmpty) {
          final bool mine = _filter == 'My posts';
          return _boardSwitch(
            _messageState(
              key: ValueKey<String>('board-empty-$_filter'),
              icon: mine ? Icons.person_rounded : Icons.handshake_rounded,
              title: _filter == 'All'
                  ? 'No open posts yet'
                  : (mine
                      ? 'You have no posts yet'
                      : 'No $_filter posts right now'),
              body: _filter == 'All'
                  ? 'Need a hand or have time to help? Start a small card.'
                  : (mine
                      ? 'Start a card when you need a teammate. Your open and closed posts show here.'
                      : 'Try another role, or post what you need.'),
              actionLabel: _uid == null ? null : 'Start a post',
              onAction: _uid == null ? null : _openCompose,
            ),
          );
        }
        final ScrollController listController = _listControllerFor(_filter);
        return _boardSwitch(
          Scrollbar(
            controller: listController,
            child: ListView.builder(
              key: ValueKey<String>('board-list-$_filter'),
              controller: listController,
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
              physics: const BouncingScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: posts.length,
              itemBuilder: (context, index) => _buildPost(posts[index]),
            ),
          ),
        );
      },
    );
  }

  Widget _buildListSkeleton() {
    return ListView(
      key: const ValueKey<String>('board-loading'),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      physics: const NeverScrollableScrollPhysics(),
      children: List<Widget>.generate(
        3,
        (int i) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: MosaicTile(
            borderRadius: AppRadii.card,
            elevation: 1,
            accent: AppColors.purpleAccent,
            baseColor: AppColors.cardSurface.withValues(alpha: 0.7),
            enableMosaic: false,
            padding: const EdgeInsets.all(14),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SquadSkeleton(width: 78, height: 20, borderRadius: 10),
                    Spacer(),
                    SquadSkeleton(width: 44, height: 10, borderRadius: 5),
                  ],
                ),
                SizedBox(height: 12),
                SquadSkeleton(width: 200, height: 14, borderRadius: 6),
                SizedBox(height: 8),
                SquadSkeleton(
                  width: double.infinity,
                  height: 10,
                  borderRadius: 5,
                ),
                SizedBox(height: 6),
                SquadSkeleton(width: 220, height: 10, borderRadius: 5),
                SizedBox(height: 14),
                SquadSkeleton(
                  width: double.infinity,
                  height: 42,
                  borderRadius: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Calm fade-and-lift swap between loading, empty, error and the list.
  Widget _boardSwitch(Widget child) {
    final bool reduce = AppMotion.reduceMotion(context);
    return AnimatedSwitcher(
      duration: reduce ? Duration.zero : AppMotion.medium,
      switchInCurve: AppMotion.easeOut,
      switchOutCurve: AppMotion.easeOut,
      transitionBuilder: (Widget child, Animation<double> animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      layoutBuilder: (Widget? currentChild, List<Widget> previousChildren) {
        return Stack(
          alignment: Alignment.center,
          children: <Widget>[
            ...previousChildren,
            if (currentChild != null) currentChild,
          ],
        );
      },
      child: child,
    );
  }

  Widget _messageState({
    Key? key,
    required IconData icon,
    required String title,
    required String body,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Center(
      key: key,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: AppColors.purpleAccent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.purpleAccent.withValues(alpha: 0.24),
                ),
              ),
              child: Icon(icon, color: AppColors.purpleAccent, size: 28),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(fontSize: 17),
            ),
            const SizedBox(height: 5),
            Text(
              body,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                height: 1.42,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              SquadPrimaryButton(
                label: actionLabel,
                icon: Icons.add_rounded,
                expand: false,
                height: 46,
                borderRadius: AppRadii.pill,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPost(CollabPost post) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final _RoleStyle style = _roleStyle(post.need);
    final bool mine = _uid != null && post.uid == _uid;
    final bool liveOpen = _openOverrides[post.id] ?? post.open;
    final bool interested = _interestOverrides[post.id] ?? post.iAmInterested;
    final int interestCount = post.interests +
        (interested == post.iAmInterested ? 0 : (interested ? 1 : -1));

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MosaicTile(
        borderRadius: AppRadii.card,
        elevation: 1,
        accent: style.color,
        mosaicVariant: post.id.hashCode.abs() % 8,
        mosaicOpacity: 0.42,
        rightSideOnly: true,
        semanticLabel: 'Open post ${post.title}',
        onTap: () => _openPostDetail(post),
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: style.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(
                      color: style.color.withValues(alpha: 0.32),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(style.icon, size: 12, color: style.color),
                      const SizedBox(width: 5),
                      Text(
                        post.need.toUpperCase(),
                        style: TextStyle(
                          color: style.color,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (!liveOpen) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.coralAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      border: Border.all(
                        color: AppColors.coralAccent.withValues(alpha: 0.3),
                      ),
                    ),
                    child: const Text(
                      'CLOSED',
                      style: TextStyle(
                        color: AppColors.coralAccent,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    _timeAgo(post.createdAt),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                ),
                if (mine && !post.id.startsWith('pending-'))
                  PopupMenuButton<String>(
                    tooltip: 'Post options',
                    padding: EdgeInsets.zero,
                    onSelected: (String value) {
                      if (value == 'close') {
                        _closePost(post);
                      } else if (value == 'reopen') {
                        _reopenPost(post);
                      }
                    },
                    itemBuilder: (_) => <PopupMenuEntry<String>>[
                      if (liveOpen)
                        const PopupMenuItem<String>(
                          value: 'close',
                          child: Text(
                            'Close post',
                            style: TextStyle(
                              color: AppColors.coralAccent,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (!liveOpen)
                        PopupMenuItem<String>(
                          value: 'reopen',
                          child: Text(
                            'Reopen post',
                            style: TextStyle(
                              color: AppColors.mintAccent,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                    child: const SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: Icon(
                          Icons.more_horiz_rounded,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              post.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleLarge?.copyWith(fontSize: 16, height: 1.22),
            ),
            if (post.details.trim().isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                post.details,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                  height: 1.42,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (post.details.length > 150) ...[
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Read full post',
                      style: TextStyle(
                        color: AppColors.cyanAccent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.cyanAccent,
                      size: 16,
                    ),
                  ],
                ),
              ],
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.primaryGradient,
                  ),
                  child: Center(
                    child: Text(
                      _initialOf(post.handle),
                      style: const TextStyle(
                        color: AppColors.onAccent,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    '@${post.handle}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(
                  Icons.people_alt_outlined,
                  size: 13,
                  color: AppColors.textMuted,
                ),
                const SizedBox(width: 4),
                Text(
                  interestCount > 0
                      ? '$interestCount interested'
                      : 'Be first to help',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            if (!mine) ...[
              const SizedBox(height: 10),
              if (interested) ...[
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
                  decoration: BoxDecoration(
                    color: AppColors.mintAccent.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(AppRadii.chip),
                    border: Border.all(
                      color: AppColors.mintAccent.withValues(alpha: 0.22),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'CONTACT',
                              style: TextStyle(
                                color: AppColors.mintAccent,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              post.contact,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      TactilePressable(
                        onTap: () => _openContact(post.contact),
                        spec: TactileSpec.soft,
                        semanticLabel: 'Open contact',
                        excludeSemantics: true,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            gradient: AppColors.primaryGradient,
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.open_in_new_rounded,
                                size: 13,
                                color: AppColors.onAccent,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Open',
                                style: TextStyle(
                                  color: AppColors.onAccent,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              SquadSecondaryButton(
                label: interested ? 'Interested' : "I'm interested",
                icon: interested
                    ? Icons.check_circle_rounded
                    : Icons.volunteer_activism_rounded,
                height: 44,
                onPressed: () => _toggleInterest(post),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ScopeSegment extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ScopeSegment({
    required this.label,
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
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : AppMotion.fast,
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color:
                selected ? AppColors.cyanAccent.withValues(alpha: 0.18) : null,
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(
              color: selected
                  ? AppColors.cyanAccent.withValues(alpha: 0.55)
                  : Colors.transparent,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.textPrimary : AppColors.textSecondary,
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  final String label;
  final bool selected;
  final _RoleStyle style;
  final VoidCallback? onTap;

  const _RoleChip({
    required this.label,
    required this.selected,
    required this.style,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool isAll = label == 'All';
    final bool isMine = label == 'My posts';
    final Color color = isAll
        ? AppColors.cyanAccent
        : (isMine ? AppColors.mintAccent : style.color);
    final IconData icon = isAll
        ? Icons.grid_view_rounded
        : (isMine ? Icons.person_rounded : style.icon);
    final bool reduce = AppMotion.reduceMotion(context);
    return TactilePressable(
      onTap: onTap,
      enabled: onTap != null,
      spec: TactileSpec.soft,
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : AppMotion.fast,
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: 0.16)
                : AppColors.navySurface.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(
              color: selected
                  ? color.withValues(alpha: 0.55)
                  : Colors.white.withValues(alpha: 0.08),
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.16),
                      blurRadius: 12,
                      spreadRadius: -4,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: selected ? color : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget? _nearLimitCounter(
  BuildContext context, {
  required int currentLength,
  required bool isFocused,
  required int? maxLength,
}) {
  if (maxLength == null || currentLength < (maxLength * 0.8).floor()) {
    return null;
  }
  return Text(
    '$currentLength/$maxLength',
    style: TextStyle(
      color: currentLength >= maxLength
          ? AppColors.coralAccent
          : AppColors.textMuted,
      fontSize: 10.5,
      fontWeight: FontWeight.w600,
    ),
  );
}

/// Full post details in a sheet: full text, author, contact rules and the
/// interest action. The card on the board shows a short preview only.
class _CollabPostSheet extends StatefulWidget {
  final CollabPost post;
  final bool mine;
  final bool liveOpen;
  final bool initiallyInterested;
  final VoidCallback onToggleInterest;
  final VoidCallback onOpenContact;

  const _CollabPostSheet({
    required this.post,
    required this.mine,
    required this.liveOpen,
    required this.initiallyInterested,
    required this.onToggleInterest,
    required this.onOpenContact,
  });

  @override
  State<_CollabPostSheet> createState() => _CollabPostSheetState();
}

class _CollabPostSheetState extends State<_CollabPostSheet> {
  late bool _interested = widget.initiallyInterested;
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final _RoleStyle style = _roleStyle(widget.post.need);
    final bool canSeeContact = _interested || widget.mine;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.84,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadii.sheet),
                ),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Scrollbar(
                controller: _scrollController,
                child: SingleChildScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: style.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(
                                AppRadii.pill,
                              ),
                              border: Border.all(
                                color: style.color.withValues(alpha: 0.32),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(style.icon, size: 12, color: style.color),
                                const SizedBox(width: 5),
                                Text(
                                  widget.post.need.toUpperCase(),
                                  style: TextStyle(
                                    color: style.color,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!widget.liveOpen) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.coralAccent.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppRadii.pill,
                                ),
                                border: Border.all(
                                  color: AppColors.coralAccent.withValues(
                                    alpha: 0.3,
                                  ),
                                ),
                              ),
                              child: const Text(
                                'CLOSED',
                                style: TextStyle(
                                  color: AppColors.coralAccent,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          Text(
                            _timeAgo(widget.post.createdAt),
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 11.5,
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: 'Close post details',
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.textSecondary,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.post.title,
                        style: textTheme.titleLarge?.copyWith(
                          fontSize: 20,
                          height: 1.22,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: AppColors.primaryGradient,
                            ),
                            child: Center(
                              child: Text(
                                _initialOf(widget.post.handle),
                                style: const TextStyle(
                                  color: AppColors.onAccent,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              '@${widget.post.handle}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (widget.post.details.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        const Text(
                          'DETAILS',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.post.details,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontFamily: AppFonts.body,
                            fontSize: 14,
                            height: 1.55,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      const Text(
                        'CONTACT',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (canSeeContact)
                        Container(
                          padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
                          decoration: BoxDecoration(
                            color: AppColors.mintAccent.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(AppRadii.chip),
                            border: Border.all(
                              color: AppColors.mintAccent.withValues(
                                alpha: 0.22,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  widget.post.contact,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              TactilePressable(
                                onTap: widget.onOpenContact,
                                spec: TactileSpec.soft,
                                semanticLabel: 'Open contact',
                                excludeSemantics: true,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: AppColors.primaryGradient,
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.pill,
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.open_in_new_rounded,
                                        size: 13,
                                        color: AppColors.onAccent,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Open',
                                        style: TextStyle(
                                          color: AppColors.onAccent,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        const Text(
                          'Contact details show after you tap "I\'m interested".',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      if (!widget.mine) ...[
                        const SizedBox(height: 14),
                        if (_interested)
                          SquadSecondaryButton(
                            label: 'Interested',
                            icon: Icons.check_circle_rounded,
                            height: 46,
                            onPressed: () {
                              widget.onToggleInterest();
                              setState(() => _interested = false);
                            },
                          )
                        else
                          SquadPrimaryButton(
                            label: "I'm interested",
                            icon: Icons.volunteer_activism_rounded,
                            height: 46,
                            onPressed: () {
                              widget.onToggleInterest();
                              setState(() => _interested = true);
                            },
                          ),
                      ],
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
}

class _NewCollabPost {
  final String title;
  final String need;
  final String details;
  final String contact;
  final int createdAt;

  const _NewCollabPost({
    required this.title,
    required this.need,
    required this.details,
    required this.contact,
    required this.createdAt,
  });
}

class _CollabComposeDialog extends StatefulWidget {
  const _CollabComposeDialog();

  @override
  State<_CollabComposeDialog> createState() => _CollabComposeDialogState();
}

class _CollabComposeDialogState extends State<_CollabComposeDialog> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _detailsController = TextEditingController();
  final TextEditingController _contactController = TextEditingController();
  String _role = CollabService.roles.first;
  String? _error;

  @override
  void dispose() {
    _titleController.dispose();
    _detailsController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  void _submit() {
    final String title = _titleController.text.trim();
    final String details = _detailsController.text.trim();
    final String contact = _contactController.text.trim();
    if (title.length < 3) {
      setState(() => _error = 'Give your post a short title (3+ characters).');
      return;
    }
    if (details.length < 5) {
      setState(() => _error = 'Add a line or two about what you need.');
      return;
    }
    if (contact.length < 3) {
      setState(
        () => _error = 'Add an email, link or @handle so people can reach you.',
      );
      return;
    }
    Navigator.of(context).pop(
      _NewCollabPost(
        title: title,
        need: _role,
        details: details,
        contact: contact,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return SquadDialogShell(
      padding: const EdgeInsets.all(AppSpacing.xl),
      maxHeightFactor: 0.88,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.purpleAccent.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.purpleAccent.withValues(alpha: 0.26),
                    ),
                  ),
                  child: Icon(
                    Icons.handshake_rounded,
                    color: AppColors.purpleAccent,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'NEW POST',
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.purpleAccent,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Find a teammate',
                        style: textTheme.headlineSmall?.copyWith(fontSize: 20),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Tell the community what you are building and who you need.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                height: 1.42,
              ),
            ),
            const SizedBox(height: 16),
            _label(textTheme, 'WHAT ARE YOU BUILDING?'),
            const SizedBox(height: 6),
            TextField(
              controller: _titleController,
              maxLength: CollabService.maxTitle,
              buildCounter: _nearLimitCounter,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                hintText: 'e.g. Fleet tracker for boda riders',
                counterText: '',
              ),
            ),
            const SizedBox(height: 14),
            _label(textTheme, 'WHO DO YOU NEED?'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: CollabService.roles
                  .map(
                    (String role) => _RoleChip(
                      label: role,
                      selected: _role == role,
                      style: _roleStyle(role),
                      onTap: () => setState(() => _role = role),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            _label(textTheme, 'DETAILS'),
            const SizedBox(height: 6),
            TextField(
              controller: _detailsController,
              maxLength: CollabService.maxDetails,
              buildCounter: _nearLimitCounter,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                hintText: 'What is the task? Time? Skill level?',
                counterText: '',
              ),
            ),
            const SizedBox(height: 14),
            _label(textTheme, 'HOW TO REACH YOU'),
            const SizedBox(height: 6),
            TextField(
              controller: _contactController,
              maxLength: CollabService.maxContact,
              buildCounter: _nearLimitCounter,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              autocorrect: false,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                hintText: 'Email, link or @handle',
                counterText: '',
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Shown to members who tap "I\'m interested".',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textMuted,
                fontSize: 11.5,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.coralAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: SquadSecondaryButton(
                    label: 'Cancel',
                    height: 46,
                    onPressed: () => Navigator.of(context).pop(null),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SquadPrimaryButton(
                    label: 'Post to board',
                    icon: Icons.send_rounded,
                    height: 46,
                    onPressed: _submit,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(TextTheme textTheme, String text) {
    return Text(
      text,
      style: textTheme.labelMedium?.copyWith(
        color: AppColors.textSecondary,
        fontSize: 10.5,
        letterSpacing: 1.2,
      ),
    );
  }
}
