import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/sync_provider.dart';
import '../services/pulse_analytics_service.dart';
import '../services/app_sounds.dart';
import '../services/squad_service.dart';
import '../theme/app_theme.dart';
import '../utils/app_haptics.dart';
import 'mosaic_tile.dart';
import 'skeleton.dart';
import 'squad_button.dart';
import 'squad_dialog_shell.dart';
import 'squad_sheet.dart';
import 'tactile.dart';

String _squadError(Object error) {
  if (error is ArgumentError) {
    final dynamic message = error.message;
    if (message != null && message.toString().isNotEmpty) {
      return message.toString();
    }
    return 'Check your details and try again.';
  }
  if (error is StateError) return error.message.toString();
  return 'Could not reach the squad server. Check your connection and try again.';
}

String _initialOf(String value) {
  final String clean = value.trim();
  if (clean.isEmpty) return '?';
  return clean.substring(0, 1).toUpperCase();
}

/// Squad Up card for the Squad tab: create or join a small team, see the
/// shared streak, weekly goal, members and today's cheers, plus the squad board.
class SquadUpSection extends StatefulWidget {
  const SquadUpSection({super.key});

  @override
  State<SquadUpSection> createState() => _SquadUpSectionState();
}

class _SquadUpSectionState extends State<SquadUpSection> {
  String? _uid;
  Stream<String?>? _idStream;
  bool _dialogOpen = false;
  bool _uidError = false;

  @override
  void initState() {
    super.initState();
    _loadUid();
  }

  Future<void> _loadUid() async {
    if (_uidError && mounted) setState(() => _uidError = false);
    String uid;
    try {
      uid = await PulseAnalyticsService().getDeviceId();
    } catch (_) {
      if (mounted) setState(() => _uidError = true);
      return;
    }
    if (!mounted) return;
    setState(() {
      _uid = uid;
      _idStream = SquadService.instance.mySquadIdStream(uid);
    });
  }

  void _reloadIdStream() {
    if (_uid == null) return;
    setState(() {
      _idStream = SquadService.instance.mySquadIdStream(_uid!);
    });
  }

  Future<void> _openCreateDialog() async {
    if (_dialogOpen) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final SyncProvider provider = context.read<SyncProvider>();
    final String? uid = _uid;
    if (uid == null) return;
    _dialogOpen = true;
    try {
      final bool? created = await showSquadDialog<bool>(
        context: context,
        builder: (_) => _CreateSquadDialog(
          uid: uid,
          handle: provider.handle,
          streak: provider.streak,
        ),
      );
      if (created == true && mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Squad created. Share the code with your friends.'),
            ),
          );
      }
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _openJoinDialog() async {
    if (_dialogOpen) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final SyncProvider provider = context.read<SyncProvider>();
    final String? uid = _uid;
    if (uid == null) return;
    _dialogOpen = true;
    try {
      final bool? joined = await showSquadDialog<bool>(
        context: context,
        builder: (_) => _JoinSquadDialog(
          uid: uid,
          handle: provider.handle,
          streak: provider.streak,
        ),
      );
      if (joined == true && mounted) {
        AppSounds.cue(AppSound.success);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Welcome to the squad.')),
          );
      }
    } finally {
      _dialogOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_uidError && _uid == null)
          _SquadMessageCard(
            icon: Icons.cloud_off_rounded,
            message: 'Could not load your squad right now.',
            actionLabel: 'Try again',
            onAction: _loadUid,
          )
        else if (_idStream == null || _uid == null)
          const _SquadLoadingCard()
        else
          StreamBuilder<String?>(
            stream: _idStream,
            builder: (context, snapshot) {
              final String squadId = snapshot.data ?? '';
              if (squadId.isEmpty) {
                if (snapshot.hasError) {
                  return _SquadMessageCard(
                    icon: Icons.cloud_off_rounded,
                    message: 'Could not load your squad right now.',
                    actionLabel: 'Try again',
                    onAction: _reloadIdStream,
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const _SquadLoadingCard();
                }
                return _buildNoSquadCard(context);
              }
              return _ActiveSquadLoader(
                key: ValueKey<String>(squadId),
                squadId: squadId,
                uid: _uid!,
              );
            },
          ),
      ],
    );
  }

  Widget _buildNoSquadCard(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return MosaicTile(
      borderRadius: AppRadii.card,
      elevation: 1,
      accent: AppColors.cyanAccent,
      mosaicVariant: 2,
      mosaicOpacity: 0.42,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.cyanAccent.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: AppColors.cyanAccent.withValues(alpha: 0.26),
                  ),
                ),
                child: Icon(
                  Icons.groups_rounded,
                  color: AppColors.cyanAccent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'YOUR SQUAD',
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.cyanAccent,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Better with your people',
                      style: textTheme.titleMedium?.copyWith(fontSize: 15.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Team up with 2 to 6 friends for a shared streak.',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
              fontSize: 12.5,
              height: 1.42,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SquadPrimaryButton(
                  label: 'Create squad',
                  icon: Icons.add_rounded,
                  height: 46,
                  onPressed: _uid == null ? null : _openCreateDialog,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SquadSecondaryButton(
                  label: 'Join with code',
                  height: 46,
                  onPressed: _uid == null ? null : _openJoinDialog,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActiveSquadLoader extends StatefulWidget {
  final String squadId;
  final String uid;

  const _ActiveSquadLoader({
    super.key,
    required this.squadId,
    required this.uid,
  });

  @override
  State<_ActiveSquadLoader> createState() => _ActiveSquadLoaderState();
}

class _ActiveSquadLoaderState extends State<_ActiveSquadLoader> {
  static const String _openKey = 'squad_card_open_v1';

  late Stream<Squad?> _squadStream;
  late Stream<List<SquadCheer>> _cheersStream;
  String _checkInKey = '';
  bool _open = false;
  bool _membersOpen = false;
  bool _cheering = false;
  bool _cheeredOptimistically = false;
  bool _leftOptimistically = false;
  bool _dialogOpen = false;
  bool _leavingStale = false;
  bool _sharing = false;
  bool _presenceRunning = false;

  @override
  void initState() {
    super.initState();
    _bind();
    _loadOpenState();
  }

  Future<void> _loadOpenState() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final bool saved = prefs.getBool(_openKey) ?? false;
      if (mounted && saved != _open) setState(() => _open = saved);
    } catch (_) {}
  }

  void _toggleOpen() {
    final bool next = !_open;
    setState(() => _open = next);
    SharedPreferences.getInstance()
        .then((SharedPreferences prefs) => prefs.setBool(_openKey, next))
        .catchError((_) => false);
  }

  @override
  void didUpdateWidget(covariant _ActiveSquadLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.squadId != widget.squadId || oldWidget.uid != widget.uid) {
      _checkInKey = '';
      _bind();
    }
  }

  void _bind() {
    _squadStream = SquadService.instance.squadStream(widget.squadId);
    _cheersStream = SquadService.instance.todayCheersStream(widget.squadId);
  }

  Future<void> _refreshPresence() async {
    if (!mounted || _presenceRunning) return;
    _presenceRunning = true;
    try {
      final SyncProvider provider = context.read<SyncProvider>();
      // Wait for the saved handle and streak before writing them to the squad.
      for (int i = 0; i < 16 && !provider.isReady; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (!mounted) return;
      }
      if (!provider.isReady) return;
      await SquadService.instance.recordDailyCheckIn(
        uid: widget.uid,
        handle: provider.handle,
        streak: provider.streak,
        squadId: widget.squadId,
      );
    } finally {
      _presenceRunning = false;
    }
  }

  void _maybeCheckIn() {
    final String date = SquadService.dateKey(DateTime.now());
    final String key = '${widget.squadId}|${widget.uid}|$date';
    if (_checkInKey == key) return;
    _checkInKey = key;
    unawaited(_refreshPresence());
  }

  Future<void> _copyCode(Squad squad) async {
    await Clipboard.setData(ClipboardData(text: squad.code));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Squad code copied.')));
  }

  Future<void> _shareCode(Squad squad) async {
    if (_sharing) return;
    _sharing = true;
    try {
      await Share.share(
        'Join my squad "${squad.name}" on My Squad! Use squad code ${squad.code}.\n\n'
        'Download: https://github.com/fortunev16-lab/fuzzy-system/releases/download/main/Squad.Ke.apk',
      );
    } finally {
      _sharing = false;
    }
  }

  Future<void> _cheer(Squad squad) async {
    if (_cheering) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _cheering = true;
    final SyncProvider provider = context.read<SyncProvider>();
    final String emoji =
        SquadService.cheerEmojis[widget.uid.hashCode.abs() %
            SquadService.cheerEmojis.length];
    setState(() => _cheeredOptimistically = true);
    try {
      await SquadService.instance.cheerSquad(
        squadId: squad.id,
        uid: widget.uid,
        handle: provider.handle,
        emoji: emoji,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Cheer sent to your squad.')),
        );
    } catch (error) {
      debugPrint('SYSLOG: Squad cheer failed: $error');
      AppHaptics.warning();
      AppSounds.cue(AppSound.error);
      if (!mounted) return;
      setState(() => _cheeredOptimistically = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Could not send the cheer. Try again.')),
        );
    } finally {
      _cheering = false;
    }
  }

  Future<void> _confirmLeave(Squad squad) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    try {
      await _confirmLeaveDialog(squad);
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _confirmLeaveDialog(Squad squad) async {
    final bool? leave = await showSquadDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final TextTheme textTheme = Theme.of(dialogContext).textTheme;
        return SquadDialogShell(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.coralAccent.withValues(alpha: 0.14),
                  border: Border.all(
                    color: AppColors.coralAccent.withValues(alpha: 0.28),
                  ),
                ),
                child: const Icon(
                  Icons.logout_rounded,
                  color: AppColors.coralAccent,
                  size: 25,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Leave ${squad.name}?',
                textAlign: TextAlign.center,
                style: textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'The shared streak and weekly goal stay with the squad. You can join again with the code.',
                textAlign: TextAlign.center,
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
                      label: 'Leave squad',
                      height: 46,
                      onPressed: () => Navigator.pop(dialogContext, true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SquadPrimaryButton(
                      label: 'Stay',
                      height: 46,
                      onPressed: () => Navigator.pop(dialogContext, false),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
    if (leave == true && mounted) {
      setState(() => _leftOptimistically = true);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('You left the squad.')));
      try {
        await SquadService.instance.leaveSquad(uid: widget.uid);
      } catch (error) {
        debugPrint('SYSLOG: Squad leave failed: $error');
        AppHaptics.warning();
        AppSounds.cue(AppSound.error);
        if (!mounted) return;
        setState(() => _leftOptimistically = false);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Could not leave the squad. Check your connection.',
              ),
            ),
          );
      }
    }
  }

  Future<void> _openEditDialog(Squad squad) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    try {
      final bool? saved = await showSquadDialog<bool>(
        context: context,
        builder: (_) => _EditSquadDialog(squad: squad, uid: widget.uid),
      );
      if (saved == true && mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Squad updated.')));
      }
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _openRemoveMembers(Squad squad) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    try {
      final bool? removed = await showSquadDialog<bool>(
        context: context,
        builder: (_) => _RemoveMemberDialog(squad: squad, uid: widget.uid),
      );
      if (removed == true && mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Member removed from the squad.')),
          );
      }
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _leaveStale() async {
    if (_leavingStale) return;
    _leavingStale = true;
    try {
      await SquadService.instance.leaveSquad(uid: widget.uid);
    } catch (error) {
      debugPrint('SYSLOG: Squad clear failed: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Could not clear the squad. Check your connection.'),
          ),
        );
    } finally {
      _leavingStale = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_leftOptimistically) return const SizedBox.shrink();
    return StreamBuilder<Squad?>(
      stream: _squadStream,
      builder: (context, squadSnap) {
        if (squadSnap.hasError && !squadSnap.hasData) {
          return _SquadMessageCard(
            icon: Icons.cloud_off_rounded,
            message: 'Could not load your squad right now.',
            actionLabel: 'Try again',
            onAction: () {
              setState(() {
                _checkInKey = '';
                _bind();
              });
            },
          );
        }
        if (!squadSnap.hasData) {
          if (squadSnap.connectionState == ConnectionState.waiting) {
            return const _SquadLoadingCard();
          }
          return _SquadMessageCard(
            icon: Icons.groups_rounded,
            message: 'This squad is no longer available.',
            actionLabel: 'Clear',
            onAction: _leaveStale,
          );
        }
        final Squad squad = squadSnap.data!;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _maybeCheckIn();
        });
        return StreamBuilder<List<SquadCheer>>(
          stream: _cheersStream,
          builder: (context, cheerSnap) {
            final List<SquadCheer> cheers =
                cheerSnap.data ?? const <SquadCheer>[];
            return _buildSquadCard(context, squad, cheers);
          },
        );
      },
    );
  }

  Widget _buildSquadCard(
    BuildContext context,
    Squad squad,
    List<SquadCheer> cheers,
  ) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final DateTime now = DateTime.now();
    final int weekCount = squad.weekCountFor(now);
    final double progress = squad.weeklyProgress(now);
    final bool alreadyCheered =
        _cheeredOptimistically ||
        cheers.any((SquadCheer cheer) => cheer.fromUid == widget.uid);
    final bool isCaptain = squad.ownerUid == widget.uid;
    final String todayKey = SquadService.dateKey(now);
    final int checkedToday = squad.members
        .where((SquadMember member) => member.lastCheckIn == todayKey)
        .length;
    final bool reduce = AppMotion.reduceMotion(context);

    return MosaicTile(
      borderRadius: AppRadii.card,
      elevation: 1,
      accent: AppColors.mintAccent,
      baseColor: const Color(0xFF121E2B),
      mosaicVariant: 5,
      mosaicOpacity: 0.46,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header row: always visible, tap to open or close the details.
          Semantics(
            button: true,
            expanded: _open,
            label: 'Your squad ${squad.name}',
            hint: _open
                ? 'Double tap to close the squad details'
                : 'Double tap to open the squad details',
            onTap: _toggleOpen,
            child: TactilePressable(
              onTap: _toggleOpen,
              spec: TactileSpec.subtle,
              provideSemantics: false,
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.mintAccent.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: AppColors.mintAccent.withValues(alpha: 0.26),
                      ),
                    ),
                    child: Icon(
                      Icons.groups_rounded,
                      color: AppColors.mintAccent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'YOUR SQUAD',
                          style: textTheme.labelMedium?.copyWith(
                            color: AppColors.mintAccent,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          squad.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleLarge?.copyWith(fontSize: 17),
                        ),
                        if (squad.nickname.isNotEmpty) ...[
                          const SizedBox(height: 1),
                          Text(
                            '\u201c${squad.nickname}\u201d',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.mintAccent,
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.coralAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      border: Border.all(
                        color: AppColors.coralAccent.withValues(alpha: 0.26),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.local_fire_department_rounded,
                          color: AppColors.coralAccent,
                          size: 13,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${squad.streak}',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!_open && !alreadyCheered) ...[
                    const SizedBox(width: 4),
                    Tooltip(
                      message: 'Cheer squad',
                      child: Semantics(
                        button: true,
                        label: 'Cheer squad',
                        excludeSemantics: true,
                        onTap: () => _cheer(squad),
                        child: TactilePressable(
                          onTap: () => _cheer(squad),
                          spec: TactileSpec.soft,
                          provideSemantics: false,
                          // 44px hit box around the 36px visual circle.
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Center(
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppColors.coralAccent.withValues(
                                    alpha: 0.12,
                                  ),
                                  border: Border.all(
                                    color: AppColors.coralAccent.withValues(
                                      alpha: 0.28,
                                    ),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.local_fire_department_rounded,
                                  color: AppColors.coralAccent,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 2),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: reduce ? Duration.zero : AppMotion.base,
                    curve: AppMotion.standard,
                    child: const Icon(
                      Icons.expand_more_rounded,
                      color: AppColors.textMuted,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 2),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: reduce ? Duration.zero : AppMotion.base,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !_open
                ? const SizedBox(width: double.infinity, height: 0)
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TactilePressable(
                                onTap: () => _copyCode(squad),
                                spec: TactileSpec.subtle,
                                semanticLabel: 'Copy squad code ${squad.code}',
                                excludeSemantics: true,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 44,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'CODE ${squad.code}',
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.0,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.copy_rounded,
                                        size: 13,
                                        color: AppColors.textSecondary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Squad options',
                              padding: EdgeInsets.zero,
                              onSelected: (String value) {
                                if (value == 'leave') {
                                  _confirmLeave(squad);
                                } else if (value == 'edit') {
                                  _openEditDialog(squad);
                                } else if (value == 'remove') {
                                  _openRemoveMembers(squad);
                                }
                              },
                              itemBuilder: (_) => <PopupMenuEntry<String>>[
                                if (isCaptain)
                                  const PopupMenuItem<String>(
                                    value: 'edit',
                                    child: Text(
                                      'Edit squad',
                                      style: TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                if (isCaptain)
                                  const PopupMenuItem<String>(
                                    value: 'remove',
                                    child: Text(
                                      'Remove a member',
                                      style: TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                const PopupMenuItem<String>(
                                  value: 'leave',
                                  child: Text(
                                    'Leave squad',
                                    style: TextStyle(
                                      color: AppColors.coralAccent,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: 0.06),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.09),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.more_horiz_rounded,
                                  size: 19,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _MiniStat(
                                icon: Icons.local_fire_department_rounded,
                                color: AppColors.coralAccent,
                                value: '${squad.streak}',
                                label: 'SQUAD STREAK',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _MiniStat(
                                icon: Icons.people_alt_rounded,
                                color: AppColors.cyanAccent,
                                value:
                                    '${squad.members.length}/${SquadService.maxMembers}',
                                label: 'MEMBERS',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'WEEKLY GOAL',
                                style: textTheme.labelMedium?.copyWith(
                                  color: AppColors.textSecondary,
                                  fontSize: 10.5,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                            Text(
                              '$weekCount of ${squad.weeklyGoal} check-ins',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 7,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.07,
                            ),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppColors.mintAccent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TactilePressable(
                          onTap: () =>
                              setState(() => _membersOpen = !_membersOpen),
                          spec: TactileSpec.subtle,
                          semanticLabel: _membersOpen
                              ? 'Hide squad members'
                              : 'Show ${squad.members.length} squad members',
                          excludeSemantics: true,
                          child: Row(
                            children: [
                              Icon(
                                Icons.people_alt_rounded,
                                color: AppColors.cyanAccent,
                                size: 15,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Members (${squad.members.length})',
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              AnimatedRotation(
                                turns: _membersOpen ? 0.5 : 0,
                                duration: reduce
                                    ? Duration.zero
                                    : AppMotion.base,
                                curve: AppMotion.standard,
                                child: const Icon(
                                  Icons.expand_more_rounded,
                                  color: AppColors.textMuted,
                                  size: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                        AnimatedSize(
                          duration: reduce ? Duration.zero : AppMotion.base,
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: !_membersOpen
                              ? const SizedBox(
                                  width: double.infinity,
                                  height: 0,
                                )
                              : Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: squad.members
                                        .map(
                                          (SquadMember member) => _MemberPill(
                                            member: member,
                                            isMe: member.uid == widget.uid,
                                            isOwner:
                                                member.uid == squad.ownerUid,
                                            checkedInToday:
                                                member.lastCheckIn == todayKey,
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              checkedToday >= squad.members.length
                                  ? Icons.check_circle_rounded
                                  : Icons.people_outline_rounded,
                              size: 13,
                              color: checkedToday > 0
                                  ? AppColors.mintAccent
                                  : AppColors.textMuted,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                checkedToday >= squad.members.length
                                    ? 'All checked in today'
                                    : '$checkedToday of ${squad.members.length} checked in today',
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (cheers.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: cheers
                                .take(3)
                                .map(
                                  (SquadCheer cheer) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.goldAccent.withValues(
                                        alpha: 0.08,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        AppRadii.pill,
                                      ),
                                      border: Border.all(
                                        color: AppColors.goldAccent.withValues(
                                          alpha: 0.18,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      '${cheer.fromHandle} cheered ${cheer.emoji}',
                                      style: const TextStyle(
                                        color: AppColors.amberSoft,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: SquadPrimaryButton(
                                label: alreadyCheered
                                    ? 'Cheered today'
                                    : 'Cheer squad',
                                icon: Icons.local_fire_department_rounded,
                                height: 44,
                                onPressed: alreadyCheered
                                    ? null
                                    : () => _cheer(squad),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SquadIconButton(
                              icon: Icons.ios_share_rounded,
                              tooltip: 'Share squad code',
                              onPressed: () => _shareCode(squad),
                              background: Colors.white.withValues(alpha: 0.07),
                              borderColor: AppColors.glassBorder,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value;
  final String label;

  const _MiniStat({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(AppRadii.chip),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberPill extends StatelessWidget {
  final SquadMember member;
  final bool isMe;
  final bool isOwner;
  final bool checkedInToday;

  const _MemberPill({
    required this.member,
    required this.isMe,
    required this.isOwner,
    required this.checkedInToday,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(
          color: isMe
              ? AppColors.cyanAccent.withValues(alpha: 0.42)
              : Colors.white.withValues(alpha: 0.09),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.primaryGradient,
            ),
            child: Center(
              child: Text(
                _initialOf(member.handle),
                style: const TextStyle(
                  color: AppColors.onAccent,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Text(
              isMe ? '${member.handle} (you)' : member.handle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (isOwner) ...[
            const SizedBox(width: 4),
            const Icon(
              Icons.star_rounded,
              size: 11,
              color: AppColors.goldAccent,
            ),
          ],
          const SizedBox(width: 4),
          Icon(
            checkedInToday ? Icons.check_circle_rounded : Icons.circle_outlined,
            size: 11,
            color: checkedInToday ? AppColors.mintAccent : AppColors.textMuted,
          ),
          if (member.streak > 0) ...[
            const SizedBox(width: 4),
            Text(
              '${member.streak}d',
              style: const TextStyle(
                color: AppColors.orangeAccent,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SquadLoadingCard extends StatelessWidget {
  const _SquadLoadingCard();

  @override
  Widget build(BuildContext context) {
    return MosaicTile(
      borderRadius: AppRadii.card,
      elevation: 1,
      accent: AppColors.cyanAccent,
      mosaicOpacity: 0.35,
      padding: EdgeInsets.all(16),
      child: Row(
        children: [
          SquadSkeleton(width: 40, height: 40, borderRadius: 13),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SquadSkeleton(width: 90, height: 10, borderRadius: 5),
                SizedBox(height: 8),
                SquadSkeleton(width: 150, height: 14, borderRadius: 6),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SquadMessageCard extends StatelessWidget {
  final IconData icon;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  const _SquadMessageCard({
    required this.icon,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return MosaicTile(
      borderRadius: AppRadii.card,
      elevation: 1,
      accent: AppColors.cyanAccent,
      mosaicOpacity: 0.3,
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      child: Row(
        children: [
          Icon(icon, color: AppColors.textMuted, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}

class _CreateSquadDialog extends StatefulWidget {
  final String uid;
  final String handle;
  final int streak;

  const _CreateSquadDialog({
    required this.uid,
    required this.handle,
    required this.streak,
  });

  @override
  State<_CreateSquadDialog> createState() => _CreateSquadDialogState();
}

class _CreateSquadDialogState extends State<_CreateSquadDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _nickController = TextEditingController();
  int _goal = SquadService.goalOptions.first;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _nickController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final String name = _nameController.text.trim();
    if (name.length < 3) {
      setState(() => _error = 'Use at least 3 characters for the squad name.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SquadService.instance.createSquad(
        uid: widget.uid,
        handle: widget.handle,
        streak: widget.streak,
        name: name,
        nickname: _nickController.text.trim(),
        weeklyGoal: _goal,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _squadError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return SquadDialogShell(
      padding: const EdgeInsets.all(AppSpacing.xl),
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
                    color: AppColors.cyanAccent.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.cyanAccent.withValues(alpha: 0.26),
                    ),
                  ),
                  child: Icon(
                    Icons.groups_rounded,
                    color: AppColors.cyanAccent,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SQUAD UP',
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.cyanAccent,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Start a squad',
                        style: textTheme.headlineSmall?.copyWith(fontSize: 20),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Pick a name for your squad. You can invite up to 5 friends with the code.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                height: 1.42,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'SQUAD NAME',
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 10.5,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _nameController,
              enabled: !_busy,
              autofocus: true,
              maxLength: 24,
              onChanged: (_) {
                if (_error != null && !_busy) setState(() => _error = null);
              },
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              decoration: const InputDecoration(
                hintText: 'e.g. Nairobi Builders',
                counterText: '',
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'SQUAD NICKNAME',
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 10.5,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _nickController,
              enabled: !_busy,
              maxLength: SquadService.maxNickname,
              onChanged: (_) {
                if (_error != null && !_busy) setState(() => _error = null);
              },
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              decoration: const InputDecoration(
                hintText: 'e.g. The Speed Demons',
                counterText: '',
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Optional. The name your squad goes by on the leaderboard.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textMuted,
                fontSize: 11.5,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'WEEKLY CHECK-IN GOAL',
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 10.5,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: SquadService.goalOptions
                  .map(
                    (int option) => _GoalChip(
                      label: '$option check-ins',
                      selected: _goal == option,
                      onTap: _busy
                          ? null
                          : () => setState(() => _goal = option),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 6),
            Text(
              'Each member check-in counts once a day.',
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
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: SquadSecondaryButton(
                    label: 'Cancel',
                    height: 46,
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SquadPrimaryButton(
                    label: 'Create',
                    icon: Icons.add_rounded,
                    height: 46,
                    isLoading: _busy,
                    onPressed: _busy ? null : _submit,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _JoinSquadDialog extends StatefulWidget {
  final String uid;
  final String handle;
  final int streak;

  const _JoinSquadDialog({
    required this.uid,
    required this.handle,
    required this.streak,
  });

  @override
  State<_JoinSquadDialog> createState() => _JoinSquadDialogState();
}

class _JoinSquadDialogState extends State<_JoinSquadDialog> {
  final TextEditingController _codeController = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final String code = SquadService.normalizeCode(_codeController.text);
    if (code.length != 6) {
      setState(() => _error = 'Enter the 6-character squad code.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SquadService.instance.joinSquad(
        code: code,
        uid: widget.uid,
        handle: widget.handle,
        streak: widget.streak,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _squadError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return SquadDialogShell(
      padding: const EdgeInsets.all(AppSpacing.xl),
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
                    color: AppColors.mintAccent.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.mintAccent.withValues(alpha: 0.26),
                    ),
                  ),
                  child: Icon(
                    Icons.group_add_rounded,
                    color: AppColors.mintAccent,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SQUAD UP',
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.mintAccent,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Join with a code',
                        style: textTheme.headlineSmall?.copyWith(fontSize: 20),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Got a code from a friend? Paste or type the 6-character code below to join their squad.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                height: 1.42,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'SQUAD CODE',
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 10.5,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _codeController,
              enabled: !_busy,
              autofocus: true,
              onChanged: (_) {
                if (_error != null && !_busy) setState(() => _error = null);
              },
              autocorrect: false,
              enableSuggestions: false,
              maxLength: 10,
              textAlign: TextAlign.center,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: 3.0,
                fontFamily: 'monospace',
              ),
              decoration: const InputDecoration(
                hintText: 'K7M2QX',
                counterText: '',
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
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: SquadSecondaryButton(
                    label: 'Cancel',
                    height: 46,
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SquadPrimaryButton(
                    label: 'Join squad',
                    icon: Icons.group_add_rounded,
                    height: 46,
                    isLoading: _busy,
                    onPressed: _busy ? null : _submit,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _GoalChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduceMotion(context);
    return TactilePressable(
      onTap: onTap,
      enabled: onTap != null,
      spec: TactileSpec.soft,
      selected: selected,
      child: AnimatedContainer(
        duration: reduce ? Duration.zero : AppMotion.fast,
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.cyanAccent.withValues(alpha: 0.16)
              : AppColors.navySurface.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(
            color: selected
                ? AppColors.cyanAccent.withValues(alpha: 0.55)
                : Colors.white.withValues(alpha: 0.09),
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.cyanAccent.withValues(alpha: 0.16),
                    blurRadius: 10,
                    spreadRadius: -4,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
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
    );
  }
}

/// Captain-only: change the squad name and weekly goal.
class _EditSquadDialog extends StatefulWidget {
  final Squad squad;
  final String uid;

  const _EditSquadDialog({required this.squad, required this.uid});

  @override
  State<_EditSquadDialog> createState() => _EditSquadDialogState();
}

class _EditSquadDialogState extends State<_EditSquadDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _nickController;
  late int _goal;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.squad.name);
    _nickController = TextEditingController(text: widget.squad.nickname);
    _goal = SquadService.goalOptions.contains(widget.squad.weeklyGoal)
        ? widget.squad.weeklyGoal
        : SquadService.goalOptions.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nickController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final String name = _nameController.text.trim();
    if (name.length < 3) {
      setState(() => _error = 'Use at least 3 characters for the squad name.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SquadService.instance.updateSquad(
        squadId: widget.squad.id,
        uid: widget.uid,
        name: name,
        nickname: _nickController.text.trim(),
        weeklyGoal: _goal,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _squadError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return SquadDialogShell(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SQUAD UP',
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.cyanAccent,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Edit squad',
              style: textTheme.headlineSmall?.copyWith(fontSize: 20),
            ),
            const SizedBox(height: 14),
            Text(
              'SQUAD NAME',
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 10.5,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _nameController,
              enabled: !_busy,
              maxLength: 24,
              onChanged: (_) {
                if (_error != null && !_busy) setState(() => _error = null);
              },
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              decoration: const InputDecoration(counterText: ''),
            ),
            const SizedBox(height: 14),
            Text(
              'SQUAD NICKNAME',
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 10.5,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _nickController,
              enabled: !_busy,
              maxLength: SquadService.maxNickname,
              onChanged: (_) {
                if (_error != null && !_busy) setState(() => _error = null);
              },
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              decoration: const InputDecoration(
                hintText: 'e.g. The Speed Demons',
                counterText: '',
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Optional. The name your squad goes by on the leaderboard.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textMuted,
                fontSize: 11.5,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'WEEKLY CHECK-IN GOAL',
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 10.5,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: SquadService.goalOptions
                  .map(
                    (int option) => _GoalChip(
                      label: '$option check-ins',
                      selected: _goal == option,
                      onTap: _busy
                          ? null
                          : () => setState(() => _goal = option),
                    ),
                  )
                  .toList(),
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
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: SquadSecondaryButton(
                    label: 'Cancel',
                    height: 46,
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SquadPrimaryButton(
                    label: 'Save',
                    icon: Icons.check_rounded,
                    height: 46,
                    isLoading: _busy,
                    onPressed: _busy ? null : _submit,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Captain-only: pick another member and remove them from the squad.
class _RemoveMemberDialog extends StatefulWidget {
  final Squad squad;
  final String uid;

  const _RemoveMemberDialog({required this.squad, required this.uid});

  @override
  State<_RemoveMemberDialog> createState() => _RemoveMemberDialogState();
}

class _RemoveMemberDialogState extends State<_RemoveMemberDialog> {
  String? _confirmUid;
  String? _busyUid;
  String? _error;

  Future<void> _remove(String memberUid) async {
    if (_busyUid != null) return;
    setState(() {
      _busyUid = memberUid;
      _error = null;
    });
    try {
      await SquadService.instance.removeMember(
        squadId: widget.squad.id,
        uid: widget.uid,
        memberUid: memberUid,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _squadError(error);
        _confirmUid = null;
      });
    } finally {
      if (mounted) setState(() => _busyUid = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<SquadMember> others = widget.squad.members
        .where((SquadMember member) => member.uid != widget.uid)
        .toList();
    return SquadDialogShell(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SQUAD UP',
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.coralAccent,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Remove a member',
              style: textTheme.headlineSmall?.copyWith(fontSize: 20),
            ),
            const SizedBox(height: 8),
            Text(
              'They leave the squad and can join again with the code.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                height: 1.42,
              ),
            ),
            const SizedBox(height: 14),
            if (others.isEmpty)
              Text(
                'No one else is in the squad yet. Share the code to add friends.',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                  height: 1.42,
                ),
              ),
            for (final SquadMember member in others) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(AppRadii.chip),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: _confirmUid == member.uid
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Remove ${member.handle}?',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: SquadSecondaryButton(
                                  label: 'Cancel',
                                  height: 38,
                                  onPressed: _busyUid != null
                                      ? null
                                      : () =>
                                            setState(() => _confirmUid = null),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SquadPrimaryButton(
                                  label: 'Remove',
                                  height: 38,
                                  isLoading: _busyUid == member.uid,
                                  onPressed: _busyUid != null
                                      ? null
                                      : () => _remove(member.uid),
                                ),
                              ),
                            ],
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  member.handle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${member.streak} day streak',
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: _busyUid != null
                                ? null
                                : () =>
                                      setState(() => _confirmUid = member.uid),
                            child: const Text(
                              'Remove',
                              style: TextStyle(
                                color: AppColors.coralAccent,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 4),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.coralAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SquadSecondaryButton(
                label: 'Close',
                height: 46,
                onPressed: _busyUid != null
                    ? null
                    : () => Navigator.of(context).pop(false),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
