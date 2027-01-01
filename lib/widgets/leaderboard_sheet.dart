import 'dart:async';
import 'dart:convert';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/leaderboard_entry.dart';
import '../services/board_movement_service.dart';
import '../services/pulse_analytics_service.dart';
import '../services/squad_service.dart';
import '../theme/app_chrome.dart';
import '../theme/app_theme.dart';
import '../utils/display_text.dart';
import 'daily_quests_card.dart';
import 'mosaic_tile.dart';
import 'skeleton.dart';
import 'squad_button.dart';
import 'squad_sheet.dart';
import 'squad_up_section.dart';
import 'tactile.dart';

/// Rows of the board shown on the main tab, below the podium (ranks 4 to 10).
const int _mainListSize = 7;

/// Members loaded per live page. "Load more" asks for the next page.
const int _boardPageSize = 100;

/// Live board data shared with the full board sheet.
class _BoardFeed extends ChangeNotifier {
  List<LeaderboardEntry> entries = const <LeaderboardEntry>[];
  bool hasMore = false;
  bool loadingMore = false;

  void publish(List<LeaderboardEntry> next, {required bool hasMore}) {
    entries = next;
    this.hasMore = hasMore;
    loadingMore = false;
    notifyListeners();
  }

  void startLoading() {
    loadingMore = true;
    notifyListeners();
  }

  void stopLoading() {
    if (!loadingMore) return;
    loadingMore = false;
    notifyListeners();
  }
}

class LeaderboardSheet extends StatefulWidget {
  const LeaderboardSheet({super.key});

  @override
  State<LeaderboardSheet> createState() => _LeaderboardSheetState();
}

class _LeaderboardSheetState extends State<LeaderboardSheet>
    with AutomaticKeepAliveClientMixin {
  String? _myDeviceId;
  Map<String, dynamic>? _myMember;
  String _selectedFilter = 'GLOBAL';
  int _boardLimit = _boardPageSize;
  late Stream<DatabaseEvent> _leaderboardStream;
  final _BoardFeed _feed = _BoardFeed();
  late final Stream<List<Squad>> _squadsStream =
      SquadService.instance.rankingStream();
  late final Stream<Map<String, int>> _questPointsStream =
      FirebaseDatabase.instance.ref('quests').onValue.map(_pointsFromQuests);
  final ScrollController _scrollController = ScrollController();

  static Map<dynamic, dynamic>? _cachedMap;
  static bool _hasLoadedOnce = false;
  static DateTime? _lastCacheWrite;
  static const Duration _cacheTtl = Duration(hours: 24);

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _initId();
    _loadFromPrefs();
    unawaited(_loadMovement());
    _leaderboardStream = PulseAnalyticsService().getLeaderboardStream(
      limit: _boardLimit,
    );
    AppChrome.tabReselectTick.addListener(_onTabReselect);
  }

  Future<void> _loadMovement() async {
    await BoardMovementService.instance.load();
    if (mounted) setState(() {});
  }

  void _onTabReselect() {
    if (AppChrome.lastReselectedTab != 2) return;
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration:
          AppMotion.reduceMotion(context) ? Duration.zero : AppMotion.medium,
      curve: AppMotion.easeOut,
    );
  }

  @override
  void dispose() {
    AppChrome.tabReselectTick.removeListener(_onTabReselect);
    _scrollController.dispose();
    _feed.dispose();
    super.dispose();
  }

  /// Member uid -> Squad Points, from the Daily Quests node.
  static Map<String, int> _pointsFromQuests(DatabaseEvent event) {
    final Map<String, int> out = <String, int>{};
    final dynamic raw = event.snapshot.value;
    if (raw is Map) {
      raw.forEach((dynamic key, dynamic value) {
        if (value is! Map) return;
        final dynamic points = value['points'];
        if (points is num) out[key.toString()] = points.toInt();
      });
    }
    return out;
  }

  /// Only the fields the board needs, so the device cache stays small.
  static Map<String, dynamic> _leanForCache(Map<dynamic, dynamic> raw) {
    final Map<String, dynamic> out = <String, dynamic>{};
    raw.forEach((dynamic key, dynamic value) {
      if (value is! Map) return;
      final Map<String, dynamic> member = <String, dynamic>{};
      for (final String field in const <String>[
        'handle',
        'nickname',
        'username',
        'displayName',
        'name',
        'streak',
        'active',
        'country',
        'tagline',
      ]) {
        if (value.containsKey(field)) member[field] = value[field];
      }
      if (member.isNotEmpty) out[key.toString()] = member;
    });
    return out;
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? rawJson = prefs.getString('cached_leaderboard_json_v1');
      if (rawJson != null && rawJson.isNotEmpty && !_hasLoadedOnce) {
        final decoded = json.decode(rawJson);
        Map<dynamic, dynamic>? cached;
        if (decoded is Map &&
            decoded['ts'] is num &&
            decoded['data'] is Map) {
          final int ageMs = DateTime.now().millisecondsSinceEpoch -
              (decoded['ts'] as num).toInt();
          if (ageMs > _cacheTtl.inMilliseconds) return;
          cached = Map<dynamic, dynamic>.from(decoded['data'] as Map);
        } else if (decoded is Map) {
          // Older cache format without a timestamp.
          cached = Map<dynamic, dynamic>.from(decoded);
        }
        if (cached != null && mounted) {
          setState(() {
            _cachedMap = cached;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _saveToPrefs(Map<String, dynamic> map) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String encoded = json.encode(<String, Object>{
        'ts': DateTime.now().millisecondsSinceEpoch,
        'data': map,
      });
      await prefs.setString('cached_leaderboard_json_v1', encoded);
    } catch (_) {}
  }

  /// Keeps the last board in memory for an instant first paint. Writes to disk
  /// at most once every 30 seconds, because presence changes arrive often.
  /// The saved board expires after 24 hours.
  void _rememberBoard(Map<dynamic, dynamic> raw) {
    _cachedMap = Map<dynamic, dynamic>.from(raw);
    _hasLoadedOnce = true;
    final DateTime now = DateTime.now();
    if (_lastCacheWrite != null &&
        now.difference(_lastCacheWrite!) < const Duration(seconds: 30)) {
      return;
    }
    _lastCacheWrite = now;
    unawaited(_saveToPrefs(_leanForCache(raw)));
  }

  Future<void> _initId() async {
    final id = await PulseAnalyticsService().getDeviceId();
    if (mounted) setState(() => _myDeviceId = id);
    // One small read of this device's own record, so "Your place" still shows
    // when the member is outside the loaded top page.
    try {
      final DataSnapshot snap = await FirebaseDatabase.instance
          .ref('leaderboard')
          .child(id)
          .get();
      if (mounted && snap.value is Map) {
        setState(
          () => _myMember = Map<String, dynamic>.from(snap.value as Map),
        );
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final bool compact = MediaQuery.sizeOf(context).width < 360;
    final double gutter = compact ? AppSpacing.pageXCompact : AppSpacing.pageX;
    final double bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return PrimaryScrollController(
      controller: _scrollController,
      child: Scrollbar(
        controller: _scrollController,
        child: SingleChildScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              gutter,
              AppSpacing.md,
              gutter,
              bottomInset + AppSpacing.navClearance + AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LEADERBOARD',
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.cyanAccent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.6,
                  ),
                ),
                const SizedBox(height: 3),
                Text('Squad', style: textTheme.headlineLarge),
                const SizedBox(height: 12),
                // The board comes first: this tab is the Squad leaderboard.
                Row(
                  children: [
                    const Icon(
                      Icons.local_fire_department_rounded,
                      color: AppColors.orangeAccent,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Top Streaks',
                        style: textTheme.titleLarge?.copyWith(fontSize: 19),
                      ),
                    ),
                    IconButton(
                      tooltip: 'How the board works',
                      onPressed: _showBoardRules,
                      icon: const Icon(
                        Icons.info_outline_rounded,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Ranked by daily streak.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _buildBoard(),
                const SizedBox(height: AppSpacing.sectionSpace),
                const SquadUpSection(),
                const SizedBox(height: AppSpacing.sm),
                const DailyQuestsCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showBoardRules() {
    showSquadDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardSurface,
        title: const Text('How the board works'),
        content: const Text(
          'Squads count as one entry. Solo members keep their own place.\n\n'
          'Entries rank by daily streak, then live presence, then name. Levels come from Daily Quest points.\n\nArrows show how each place moved since last week.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  /// Gentle fade-in when the board replaces its skeleton or empty state.
  Widget _fadeIn(Widget child) {
    final bool reduce = AppMotion.reduceMotion(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: reduce ? 1.0 : 0.0, end: 1.0),
      duration: reduce ? Duration.zero : AppMotion.medium,
      curve: AppMotion.easeOut,
      builder: (BuildContext context, double value, Widget? child) =>
          Opacity(opacity: value, child: child),
      child: child,
    );
  }

  Widget _buildBoardSkeleton() {
    return Column(
      children: List<Widget>.generate(
        4,
        (int i) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: MosaicTile(
            borderRadius: AppRadii.cardSmall,
            elevation: 1,
            accent: AppColors.cyanAccent,
            mosaicOpacity: 0.3,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: const Row(
              children: [
                SquadSkeleton(width: 26, height: 14, borderRadius: 5),
                SizedBox(width: 10),
                SquadSkeleton(width: 42, height: 42, shape: BoxShape.circle),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SquadSkeleton(width: 120, height: 12, borderRadius: 5),
                      SizedBox(height: 6),
                      SquadSkeleton(width: 70, height: 9, borderRadius: 5),
                    ],
                  ),
                ),
                SizedBox(width: 8),
                SquadSkeleton(width: 36, height: 22, borderRadius: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The board list: squads take one place each, members without a squad
  /// keep their own place. Every member on the board is ranked, and the full
  /// list opens in its own window so this tab stays calm.
  void _retryBoard() {
    _feed.stopLoading();
    setState(() {
      _leaderboardStream = PulseAnalyticsService().getLeaderboardStream(
        limit: _boardLimit,
      );
    });
    _initId();
  }

  /// Asks the live query for one more page of members.
  void _loadMoreBoard() {
    if (_feed.loadingMore) return;
    _feed.startLoading();
    setState(() {
      _boardLimit += _boardPageSize;
      _leaderboardStream = PulseAnalyticsService().getLeaderboardStream(
        limit: _boardLimit,
      );
    });
  }

  /// Sends the fresh board to the full board sheet after this frame.
  void _publishFeed(List<LeaderboardEntry> entries, bool hasMore) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _feed.publish(entries, hasMore: hasMore);
    });
  }

  void _stopFeedLoading() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _feed.stopLoading();
    });
  }

  Widget _buildBoard() {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return StreamBuilder<DatabaseEvent>(
      stream: _leaderboardStream,
      builder: (context, snapshot) {
        final dynamic live = snapshot.data?.snapshot.value;
        if (live is Map) _rememberBoard(live);
        if (snapshot.hasError) _stopFeedLoading();

        final Map<dynamic, dynamic>? effectiveMap =
            live is Map ? Map<dynamic, dynamic>.from(live) : _cachedMap;

        if (effectiveMap == null) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    const Icon(
                      Icons.cloud_off_rounded,
                      color: AppColors.textMuted,
                      size: 30,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Could not load the board. Check your connection.',
                      style: textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _retryBoard,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _buildBoardSkeleton();
          }
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.groups_rounded,
                    color: AppColors.textMuted,
                    size: 30,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No members on the board yet.',
                    style: textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Connect on the Hub to take the first place.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        return StreamBuilder<List<Squad>>(
          stream: _squadsStream,
          builder: (context, squadSnap) {
            if (!squadSnap.hasData &&
                squadSnap.connectionState == ConnectionState.waiting) {
              return _buildBoardSkeleton();
            }
            final List<Squad> squads = squadSnap.data ?? const <Squad>[];
            return StreamBuilder<Map<String, int>>(
              stream: _questPointsStream,
              builder: (context, pointsSnap) {
                final Map<String, int> questPoints =
                    pointsSnap.data ?? const <String, int>{};
                final Map<dynamic, dynamic> boardMap =
                    Map<dynamic, dynamic>.from(effectiveMap);
                final String? myUid = _myDeviceId;
                final Map<String, dynamic>? myMember = _myMember;
                if (myUid != null &&
                    myUid.isNotEmpty &&
                    myMember != null &&
                    !boardMap.containsKey(myUid)) {
                  boardMap[myUid] = myMember;
                }
                final List<LeaderboardEntry> entries = LeaderboardEntry.build(
                  members: boardMap,
                  squads: squads,
                  myUid: myUid ?? '',
                  questPoints: questPoints,
                );
                final Map<String, int> rankByKey = <String, int>{};
                for (int i = 0; i < entries.length; i++) {
                  rankByKey[entries[i].key] = i + 1;
                }
                BoardMovementService.instance.record(rankByKey);
                final bool hasMore = live is Map && live.length >= _boardLimit;
                final bool myInLive =
                    live is Map &&
                    myUid != null &&
                    live.containsKey(myUid);
                _publishFeed(entries, hasMore);
                return _fadeIn(
                  _buildBoardContent(
                    entries,
                    hasMore: hasMore,
                    myInLive: myInLive,
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildBoardContent(
    List<LeaderboardEntry> entries, {
    required bool hasMore,
    required bool myInLive,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<LeaderboardEntry> filtered = entries
        .where((LeaderboardEntry e) => e.matchesCountry(_selectedFilter))
        .toList();
    final int kenyaCount =
        entries.where((LeaderboardEntry e) => e.matchesCountry('KE')).length;

    final Widget chips = _buildFilterChips(
      entries.length,
      kenyaCount,
      hasMore: hasMore,
    );
    if (filtered.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          chips,
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceRaised.withValues(alpha: 0.65),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.public_off_rounded,
                      color: AppColors.textMuted,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _selectedFilter == 'GLOBAL'
                        ? 'No one on the board yet.'
                        : 'No one in $_selectedFilter yet.',
                    style: textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _selectedFilter == 'GLOBAL'
                        ? 'Connect on the Hub to take the first place.'
                        : 'Switch to Global to see everyone.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (_selectedFilter != 'GLOBAL') ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () =>
                          setState(() => _selectedFilter = 'GLOBAL'),
                      child: const Text('Show Global'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    }

    final bool hasPodium = filtered.length >= 3;
    final int firstRow = hasPodium ? 3 : 0;
    final int lastRow = (firstRow + _mainListSize).clamp(0, filtered.length);
    final int myIndex = filtered.indexWhere((LeaderboardEntry e) => e.isMine);
    final bool pinMine = myIndex >= lastRow;
    final bool meRankKnown =
        !hasMore || myInLive || (myIndex >= 0 && filtered[myIndex].isSquad);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        chips,
        const SizedBox(height: AppSpacing.md),
        if (hasPodium) ...[
          MosaicTile(
            borderRadius: AppRadii.card + 2,
            elevation: 2,
            accent: AppColors.goldAccent,
            mosaicVariant: 6,
            mosaicOpacity: 0.30,
            rightSideOnly: false,
            padding: const EdgeInsets.fromLTRB(10, 18, 10, 16),
            child: _buildPodium(filtered),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (pinMine) ...[
          const _SectionCaption('YOUR PLACE'),
          const SizedBox(height: 6),
          _LeaderboardRow(
            rank: meRankKnown ? myIndex + 1 : null,
            entry: filtered[myIndex],
            index: myIndex,
            movement: meRankKnown
                ? BoardMovementService.instance.deltaFor(
                    filtered[myIndex].key,
                    myIndex + 1,
                  )
                : null,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (firstRow < lastRow) ...[
          if (firstRow > 0) ...[
            _SectionCaption('RANKS ${firstRow + 1}\u2013$lastRow'),
            const SizedBox(height: 6),
          ],
          MosaicTile(
            borderRadius: AppRadii.card,
            elevation: 1,
            accent: AppColors.cyanAccent,
            mosaicOpacity: 0.22,
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (int i = firstRow; i < lastRow; i++) ...[
                  if (i > firstRow)
                    Divider(
                      height: 1,
                      indent: 56,
                      endIndent: 14,
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  _LeaderboardRow(
                    rank: i + 1,
                    entry: filtered[i],
                    index: i,
                    embedded: true,
                    movement: BoardMovementService.instance.deltaFor(
                      filtered[i].key,
                      i + 1,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (filtered.length > lastRow) ...[
          const SizedBox(height: AppSpacing.sm),
          SquadSecondaryButton(
            label:
                'View full board · ${filtered.length}${hasMore ? '+' : ''} ${filtered.length == 1 && !hasMore ? 'entry' : 'entries'}',
            icon: Icons.list_rounded,
            height: 46,
            onPressed: _openFullBoard,
          ),
        ],
      ],
    );
  }

  Future<void> _openFullBoard() {
    return showSquadSheet<void>(
      context: context,
      builder: (_) => _FullBoardSheet(
        feed: _feed,
        initialFilter: _selectedFilter,
        onFilterChanged: (String filter) {
          if (!mounted) return;
          setState(() => _selectedFilter = filter);
        },
        onLoadMore: _loadMoreBoard,
      ),
    );
  }

  Widget _buildPodium(List<LeaderboardEntry> entries) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: _buildPodiumColumn(
            rank: 2,
            entry: entries[1],
            pillarHeight: 96,
            ringColor: const Color(0xFF8FA3BF),
            pillarGrad: const [Color(0xFF2A3A52), Color(0xFF131D2F)],
            numColor: const Color(0xFFE2E8F0),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildPodiumColumn(
            rank: 1,
            entry: entries[0],
            pillarHeight: 134,
            ringColor: const Color(0xFFF0B454),
            pillarGrad: const [Color(0xFF6A4715), Color(0xFF2A1D0B)],
            numColor: const Color(0xFFFFE08A),
            hasCrown: true,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildPodiumColumn(
            rank: 3,
            entry: entries[2],
            pillarHeight: 80,
            ringColor: const Color(0xFF39C9BE),
            pillarGrad: const [Color(0xFF12545C), Color(0xFF0B2029)],
            numColor: const Color(0xFF7CE7D9),
          ),
        ),
      ],
    );
  }

  Widget _buildPodiumColumn({
    required int rank,
    required LeaderboardEntry entry,
    required double pillarHeight,
    required Color ringColor,
    required List<Color> pillarGrad,
    required Color numColor,
    bool hasCrown = false,
  }) {
    final double avatarSize = rank == 1 ? 62 : 52;

    return TactilePressable(
      onTap: () => _showMemberCard(context, rank, entry),
      spec: TactileSpec.soft,
      semanticLabel: 'Open ${entry.name}',
      provideSemantics: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasCrown)
            const Padding(
              padding: EdgeInsets.only(bottom: 3),
              child: Icon(
                Icons.workspace_premium_rounded,
                color: Color(0xFFF0B454),
                size: 22,
              ),
            )
          else
            const SizedBox(height: 25),
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: avatarSize,
                height: avatarSize,
                decoration: BoxDecoration(
                  shape: entry.isSquad ? BoxShape.rectangle : BoxShape.circle,
                  borderRadius: entry.isSquad
                      ? BorderRadius.circular(rank == 1 ? 20 : 16)
                      : null,
                  color: const Color(0xFF1B263C),
                  border: Border.all(color: ringColor, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: ringColor.withValues(alpha: 0.26),
                      blurRadius: 14,
                      spreadRadius: -2,
                    ),
                  ],
                ),
              ),
              Positioned.fill(
                child: Center(
                  child: Text(
                    _entryInitial(entry),
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: rank == 1 ? 24 : 20,
                    ),
                  ),
                ),
              ),
              if (entry.anyActive)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      color: AppColors.online,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.deepNavy, width: 2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            entry.name.orPlaceholder(entry.isSquad ? 'Squad' : 'Member'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 3),
          Text(
            '${entry.streak}d',
            style: const TextStyle(
              color: AppColors.orangeAccent,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          if (entry.isMine)
            Container(
              margin: const EdgeInsets.only(top: 3),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.cyanAccent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'YOU',
                style: TextStyle(
                  color: AppColors.cyanAccent,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          const SizedBox(height: 8),
          Container(
            height: pillarHeight,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: pillarGrad,
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
              border: Border.all(
                color: ringColor.withValues(alpha: 0.32),
                width: 1,
              ),
            ),
            child: Center(
              child: Text(
                '$rank',
                style: TextStyle(
                  color: numColor,
                  fontSize: rank == 1 ? 38 : 30,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips(
    int globalCount,
    int kenyaCount, {
    bool hasMore = false,
  }) {
    final String plus = hasMore ? '+' : '';
    final bool isGlobal = _selectedFilter == 'GLOBAL';
    final bool isKenya = _selectedFilter == 'KE' ||
        _selectedFilter == 'KEN' ||
        _selectedFilter == 'KENYA';

    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (Rect bounds) {
        return const LinearGradient(
          colors: [
            Colors.transparent,
            Colors.white,
            Colors.white,
            Colors.transparent,
          ],
          stops: [0.0, 0.025, 0.94, 1.0],
        ).createShader(bounds);
      },
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _BoardFilterChip(
              label: 'Global ($globalCount$plus)',
              icon: Icons.public_rounded,
              selected: isGlobal,
              onTap: () {
                setState(() => _selectedFilter = 'GLOBAL');
              },
            ),
            const SizedBox(width: 8),
            _BoardFilterChip(
              label: 'Kenya ($kenyaCount$plus)',
              icon: Icons.flag_rounded,
              selected: isKenya,
              onTap: () {
                setState(() => _selectedFilter = 'KE');
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCaption extends StatelessWidget {
  final String label;

  const _SectionCaption(this.label);

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        color: AppColors.textMuted,
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.4,
      ),
    );
  }
}

class _BoardFilterChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _BoardFilterChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactilePressable(
      onTap: onTap,
      spec: TactileSpec.soft,
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: AnimatedContainer(
          duration: AppMotion.reduceMotion(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            gradient: selected ? AppColors.primaryGradient : null,
            color:
                selected ? null : AppColors.navySurface.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(
              color: selected
                  ? Colors.white.withValues(alpha: 0.22)
                  : Colors.white.withValues(alpha: 0.08),
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppColors.cyanAccent.withValues(alpha: 0.18),
                      blurRadius: 12,
                      spreadRadius: -4,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? AppColors.onAccent : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.onAccent : AppColors.textPrimary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One row of the board. Used on the main tab and in the full board window.
class _LeaderboardRow extends StatelessWidget {
  /// Null when the member sits outside the loaded page, so the rank is unknown.
  final int? rank;
  final LeaderboardEntry entry;
  final int index;

  /// Places moved since last week. Positive is up, null is unknown.
  final int? movement;

  /// True when the row sits inside the board panel instead of its own card.
  final bool embedded;

  const _LeaderboardRow({
    required this.rank,
    required this.entry,
    required this.index,
    this.movement,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool isMe = entry.isMine;
    final Color accent = isMe
        ? AppColors.cyanAccent
        : (entry.isSquad ? AppColors.mintAccent : AppColors.purpleAccent);
    final Color avatarColor = _avatarColorFor(entry.name, rank ?? 0);
    final String levelTitle = entry.level.title;
    final String rankLabel = rank == null ? '\u2014' : '#$rank';
    final int? move = movement;
    final String moveLabel = move == null || move == 0
        ? ''
        : (move > 0
              ? ', up $move ${move == 1 ? 'place' : 'places'} from last week'
              : ', down ${-move} ${-move == 1 ? 'place' : 'places'} from last week');

    final String label =
        (rank == null
                ? 'Your place, ${entry.name}, ${entry.streak} day streak'
                : 'Rank $rank, ${entry.name}, ${entry.streak} day streak') +
            moveLabel;
    void open() => _showMemberCard(context, rank, entry);

    final Widget content = LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // Drop the level chip on tight rows and large text so nothing clips.
          final double textScale = MediaQuery.textScalerOf(
            context,
          ).scale(1.0).clamp(1.0, 1.3);
          final bool showLevel =
              entry.points > 0 &&
              constraints.maxWidth >= 332 + (textScale - 1) * 150;
          return Row(
        children: [
          SizedBox(
            width: 32,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.center,
                  child: Text(
                    rankLabel,
                    maxLines: 1,
                    style: TextStyle(
                      color: isMe
                          ? AppColors.cyanAccent
                          : AppColors.textSecondary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (move != null && move != 0) ...[
                  const SizedBox(height: 1),
                  _MovementHint(delta: move),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: entry.isSquad ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: entry.isSquad ? BorderRadius.circular(14) : null,
              color: isMe
                  ? AppColors.cyanAccent.withValues(alpha: 0.20)
                  : avatarColor.withValues(alpha: 0.22),
              border: Border.all(
                color: isMe
                    ? AppColors.cyanAccent.withValues(alpha: 0.65)
                    : avatarColor.withValues(alpha: 0.40),
                width: 1.2,
              ),
            ),
            child: Center(
              child: Text(
                _entryInitial(entry),
                style: TextStyle(
                  color: isMe ? AppColors.cyanAccent : Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    entry.name.orPlaceholder(
                      entry.isSquad ? 'Squad' : 'Member',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (isMe)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cyanAccent,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'YOU',
                      style: TextStyle(
                        color: AppColors.onAccent,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                else if (entry.anyActive)
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppColors.online,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
          if (showLevel) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.goldAccent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.goldAccent.withValues(alpha: 0.28),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.bolt_rounded,
                    size: 11,
                    color: AppColors.amberSoft,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    levelTitle,
                    style: const TextStyle(
                      color: AppColors.amberSoft,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (entry.streak > 0) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.orangeAccent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.orangeAccent.withValues(alpha: 0.26),
                ),
              ),
              child: Text(
                '${entry.streak}d',
                style: const TextStyle(
                  color: AppColors.orangeAccent,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
            ],
          );
        },
    );

    if (embedded) {
      return Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: open,
        child: TactilePressable(
          onTap: open,
          spec: TactileSpec.soft,
          provideSemantics: false,
          child: ColoredBox(
            color: isMe
                ? accent.withValues(alpha: 0.08)
                : Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              child: content,
            ),
          ),
        ),
      );
    }

    return MosaicTile(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      borderRadius: AppRadii.cardSmall,
      elevation: isMe ? 2 : 1,
      accent: accent,
      selected: isMe,
      mosaicVariant: index,
      semanticLabel: label,
      onTap: open,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: content,
    );
  }
}

/// Small, quiet rank change since last week: an arrow and the place count.
class _MovementHint extends StatelessWidget {
  final int delta;

  const _MovementHint({required this.delta});

  @override
  Widget build(BuildContext context) {
    final bool up = delta > 0;
    final Color color = up ? AppColors.mintAccent : AppColors.coralAccent;
    return ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              up ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded,
              size: 12,
              color: color,
            ),
            Text(
              '${delta.abs()}',
              style: TextStyle(
                color: color,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                height: 1.0,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens a member or squad card with the details that no longer sit on the
/// row: country, level points, nickname, slogan and live status.
Future<void> _showMemberCard(
  BuildContext context,
  int? rank,
  LeaderboardEntry entry,
) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showSquadSheet<void>(
    context: context,
    builder: (sheetContext) {
      final TextTheme textTheme = Theme.of(sheetContext).textTheme;
      final bool hasCountry = entry.country.isNotEmpty && entry.country != 'XX';
      final bool isMe = entry.isMine;
      final Color avatarColor = _avatarColorFor(entry.name, rank ?? 0);
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadii.sheet),
              ),
              border: Border.all(color: AppColors.glassBorder),
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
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
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: entry.isSquad
                              ? BoxShape.rectangle
                              : BoxShape.circle,
                          borderRadius:
                              entry.isSquad ? BorderRadius.circular(16) : null,
                          color: avatarColor.withValues(alpha: 0.22),
                          border: Border.all(
                            color: avatarColor.withValues(alpha: 0.45),
                            width: 1.2,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            _entryInitial(entry),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 20,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${entry.isSquad ? 'SQUAD' : 'MEMBER'} · ${rank == null ? 'YOUR PLACE' : 'RANK #$rank'}',
                              style: textTheme.labelMedium?.copyWith(
                                color: AppColors.cyanAccent,
                                fontSize: 10.5,
                                letterSpacing: 1.4,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              entry.name.orPlaceholder(
                                entry.isSquad ? 'Squad' : 'Member',
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleLarge?.copyWith(
                                fontSize: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close member card',
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.textSecondary,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _DetailChip(
                        icon: Icons.local_fire_department_rounded,
                        color: AppColors.coralAccent,
                        label:
                            '${entry.streak} day${entry.streak == 1 ? '' : 's'} streak',
                      ),
                      if (entry.points > 0)
                        _DetailChip(
                          icon: Icons.bolt_rounded,
                          color: AppColors.goldAccent,
                          label: '${entry.level.title} · ${entry.points} pts',
                        ),
                      if (hasCountry)
                        _DetailChip(
                          icon: Icons.public_rounded,
                          color: AppColors.cyanAccent,
                          label: entry.country,
                        ),
                      if (entry.isSquad)
                        _DetailChip(
                          icon: Icons.groups_rounded,
                          color: AppColors.mintAccent,
                          label:
                              '${entry.memberCount} ${entry.memberCount == 1 ? 'member' : 'members'}',
                        ),
                      _DetailChip(
                        icon: Icons.circle,
                        color: entry.anyActive
                            ? AppColors.online
                            : AppColors.textMuted,
                        label: entry.anyActive
                            ? (entry.isSquad
                                ? '${entry.liveCount} live now'
                                : 'Online now')
                            : 'Offline',
                      ),
                      if (isMe)
                        _DetailChip(
                          icon: Icons.person_rounded,
                          color: AppColors.cyanAccent,
                          label: 'This is you',
                        ),
                    ],
                  ),
                  if (entry.nickname.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'SQUAD NICKNAME',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '\u201c${entry.nickname}\u201d',
                      style: TextStyle(
                        color: AppColors.mintAccent,
                        fontSize: 14,
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (!entry.isSquad) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'SLOGAN',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      entry.tagline.isUsable ? entry.tagline : 'No slogan set',
                      style: TextStyle(
                        color: entry.tagline.isEmpty
                            ? AppColors.textMuted
                            : AppColors.textPrimary,
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                        fontStyle: entry.tagline.isEmpty
                            ? FontStyle.italic
                            : FontStyle.normal,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _DetailChip extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;

  const _DetailChip({
    required this.icon,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

String _entryInitial(LeaderboardEntry entry) {
  final String clean = entry.name.trim();
  if (clean.isEmpty) return '?';
  return clean.substring(0, 1).toUpperCase();
}

Color _avatarColorFor(String handle, int rank) {
  final colors = [
    const Color(0xFFEC4899),
    const Color(0xFF8B5CF6),
    const Color(0xFF3B82F6),
    const Color(0xFF10B981),
    const Color(0xFFF97316),
    const Color(0xFF06B6D4),
  ];
  if (handle.isEmpty) return colors[0];
  return colors[handle.codeUnitAt(0) % colors.length];
}

/// The full board in its own window: search, filter and a lazy list of every
/// squad and solo member.
class _FullBoardSheet extends StatefulWidget {
  final _BoardFeed feed;
  final String initialFilter;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onLoadMore;

  const _FullBoardSheet({
    required this.feed,
    required this.initialFilter,
    required this.onFilterChanged,
    required this.onLoadMore,
  });

  @override
  State<_FullBoardSheet> createState() => _FullBoardSheetState();
}

class _FullBoardSheetState extends State<_FullBoardSheet> {
  static const String _searchPrefsKey = 'leaderboard_search_v1';

  late String _filter = widget.initialFilter;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  bool _squadsOnly = false;
  Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    _loadSavedSearch();
  }

  Future<void> _loadSavedSearch() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String saved = prefs.getString(_searchPrefsKey) ?? '';
      if (!mounted || saved.isEmpty) return;
      _searchController.text = saved;
      setState(() => _query = saved);
    } catch (_) {}
  }

  void _onSearchChanged(String value) {
    setState(() => _query = value);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), () {
      SharedPreferences.getInstance()
          .then(
            (SharedPreferences prefs) =>
                prefs.setString(_searchPrefsKey, value.trim()),
          )
          .catchError((_) => false);
    });
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _setFilter(String filter) {
    if (_filter == filter) return;
    setState(() => _filter = filter);
    widget.onFilterChanged(filter);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.feed,
      builder: (BuildContext context, Widget? _) => _buildSheet(context),
    );
  }

  Widget _buildSheet(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final EdgeInsets insets = MediaQuery.viewInsetsOf(context);
    final double bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final List<LeaderboardEntry> entries = widget.feed.entries;
    final bool hasMore = widget.feed.hasMore;
    final bool loadingMore = widget.feed.loadingMore;
    final String plus = hasMore ? '+' : '';
    final List<LeaderboardEntry> byCountry = entries
        .where((LeaderboardEntry e) => e.matchesCountry(_filter))
        .where((LeaderboardEntry e) => !_squadsOnly || e.isSquad)
        .toList();
    final int globalCount = entries.length;
    final int kenyaCount = entries
        .where((LeaderboardEntry e) => e.matchesCountry('KE'))
        .length;
    final String query = _query.trim().toLowerCase();
    final List<int> shown = <int>[];
    for (int i = 0; i < byCountry.length; i++) {
      final LeaderboardEntry entry = byCountry[i];
      if (query.isEmpty ||
          entry.name.toLowerCase().contains(query) ||
          entry.nickname.toLowerCase().contains(query)) {
        shown.add(i);
      }
    }
    final bool isGlobal = _filter == 'GLOBAL';
    final bool isKenya =
        _filter == 'KE' || _filter == 'KEN' || _filter == 'KENYA';

    return Padding(
      padding: EdgeInsets.only(bottom: insets.bottom),
      child: DraggableScrollableSheet(
        initialChildSize: 0.92,
        minChildSize: 0.55,
        maxChildSize: 0.96,
        expand: false,
        builder: (BuildContext context, ScrollController scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: AppColors.deepNavy,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadii.sheet),
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'FULL BOARD',
                              style: textTheme.labelMedium?.copyWith(
                                color: AppColors.cyanAccent,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Squads & members',
                              style: textTheme.titleLarge?.copyWith(
                                fontSize: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close full board',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.textSecondary,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search squads or members',
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: AppColors.textMuted,
                        size: 20,
                      ),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                _onSearchChanged('');
                              },
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: AppColors.textMuted,
                              ),
                            ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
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
                        stops: [0.0, 0.03, 0.95, 1.0],
                      ).createShader(bounds);
                    },
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _BoardFilterChip(
                            label: 'Global ($globalCount$plus)',
                            icon: Icons.public_rounded,
                            selected: isGlobal,
                            onTap: () => _setFilter('GLOBAL'),
                          ),
                          const SizedBox(width: 8),
                          _BoardFilterChip(
                            label: 'Kenya ($kenyaCount$plus)',
                            icon: Icons.flag_rounded,
                            selected: isKenya,
                            onTap: () => _setFilter('KE'),
                          ),
                          const SizedBox(width: 8),
                          _BoardFilterChip(
                            label: 'Squads only',
                            icon: Icons.groups_rounded,
                            selected: _squadsOnly,
                            onTap: () =>
                                setState(() => _squadsOnly = !_squadsOnly),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: shown.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceRaised.withValues(
                                      alpha: 0.65,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.search_off_rounded,
                                    color: AppColors.textMuted,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  query.isEmpty
                                      ? 'No one here yet.'
                                      : 'No squads or members match \u201c${_query.trim()}\u201d.',
                                  style: textTheme.bodyMedium,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  query.isEmpty
                                      ? 'Try another filter to see more people.'
                                      : 'Try a shorter name, or clear the search.',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                if (query.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  TextButton(
                                    onPressed: () {
                                      _searchController.clear();
                                      _onSearchChanged('');
                                    },
                                    child: const Text('Clear search'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        )
                      : Scrollbar(
                          controller: scrollController,
                          child: ListView.builder(
                            controller: scrollController,
                            physics: const BouncingScrollPhysics(
                              parent: AlwaysScrollableScrollPhysics(),
                            ),
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: EdgeInsets.fromLTRB(
                              20,
                              4,
                              20,
                              bottomInset + 24,
                            ),
                            itemCount: shown.length + (hasMore ? 1 : 0),
                            itemBuilder: (context, i) {
                              if (i == shown.length) {
                                return Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: SquadSecondaryButton(
                                    label: loadingMore
                                        ? 'Loading...'
                                        : 'Load more',
                                    icon: loadingMore
                                        ? null
                                        : Icons.expand_more_rounded,
                                    height: 46,
                                    onPressed: loadingMore
                                        ? null
                                        : widget.onLoadMore,
                                  ),
                                );
                              }
                              final int index = shown[i];
                              return _LeaderboardRow(
                                rank: index + 1,
                                entry: byCountry[index],
                                index: index,
                                movement: BoardMovementService.instance
                                    .deltaFor(
                                      byCountry[index].key,
                                      index + 1,
                                    ),
                              );
                            },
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
}
