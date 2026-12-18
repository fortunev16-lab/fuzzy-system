import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/sync_provider.dart';
import '../services/pulse_analytics_service.dart';
import '../theme/app_theme.dart';
import 'champion_spotlight_dialog.dart';
import 'pressable_scale.dart';
import 'premium_gradient_card.dart';

class LeaderboardSheet extends StatefulWidget {
  const LeaderboardSheet({super.key});

  @override
  State<LeaderboardSheet> createState() => _LeaderboardSheetState();
}

class _LeaderboardSheetState extends State<LeaderboardSheet>
    with AutomaticKeepAliveClientMixin {
  String? _myDeviceId;
  String _selectedFilter = 'GLOBAL';
  late Stream<DatabaseEvent> _leaderboardStream;
  final ScrollController _scrollController = ScrollController();

  static Map<dynamic, dynamic>? _cachedMap;
  static bool _hasLoadedOnce = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _initId();
    _loadFromPrefs();
    _leaderboardStream = PulseAnalyticsService().getLeaderboardStream();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? rawJson = prefs.getString('cached_leaderboard_json_v1');
      if (rawJson != null && rawJson.isNotEmpty && !_hasLoadedOnce) {
        final decoded = json.decode(rawJson);
        if (decoded is Map && mounted) {
          setState(() {
            _cachedMap = Map<dynamic, dynamic>.from(decoded);
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _saveToPrefs(Map<dynamic, dynamic> map) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String encoded = json.encode(map);
      await prefs.setString('cached_leaderboard_json_v1', encoded);
    } catch (_) {}
  }

  Future<void> _initId() async {
    final id = await PulseAnalyticsService().getDeviceId();
    if (mounted) setState(() => _myDeviceId = id);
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
                  'SQUAD',
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.cyanAccent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.6,
                  ),
                ),
                const SizedBox(height: 3),
                Text('Leaderboard', style: textTheme.headlineLarge),
                const SizedBox(height: AppSpacing.md),
                _buildSpotlightHeader(),
                const SizedBox(height: AppSpacing.lg),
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
                        'Top Squad Streaks',
                        style: textTheme.titleLarge?.copyWith(fontSize: 19),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Members ranked by daily active streaks & live presence. ⚡',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                StreamBuilder<DatabaseEvent>(
                  stream: _leaderboardStream,
                  builder: (context, snapshot) {
                    if (snapshot.hasData &&
                        snapshot.data?.snapshot.value != null) {
                      try {
                        final raw = snapshot.data!.snapshot.value;
                        if (raw is Map) {
                          _cachedMap = Map<dynamic, dynamic>.from(raw);
                          _hasLoadedOnce = true;
                          _saveToPrefs(_cachedMap!);
                        }
                      } catch (_) {}
                    }

                    final Map<dynamic, dynamic>? effectiveMap =
                        (snapshot.hasData &&
                                snapshot.data?.snapshot.value != null &&
                                snapshot.data!.snapshot.value is Map)
                            ? Map<dynamic, dynamic>.from(
                                snapshot.data!.snapshot.value as Map)
                            : _cachedMap;

                    if (effectiveMap == null) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(40),
                            child: CircularProgressIndicator(
                              color: AppColors.cyanAccent,
                            ),
                          ),
                        );
                      }
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(40),
                          child: Text(
                            'No members yet. Be the first to join!',
                            style: textTheme.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }

                    final map = effectiveMap;
                    final allEntries = map.entries.where((e) {
                      if (e.value is! Map) return false;
                      final u = Map<dynamic, dynamic>.from(e.value as Map);
                      return PulseAnalyticsService.extractNickname(u)
                          .isNotEmpty;
                    }).toList();

                    final Map<String, int> countryCounts = {};
                    for (var e in allEntries) {
                      final country = (e.value['country'] as String? ?? 'XX')
                          .toUpperCase()
                          .trim();
                      if (country.isNotEmpty) {
                        countryCounts[country] =
                            (countryCounts[country] ?? 0) + 1;
                      }
                    }

                    var filteredItems = allEntries;
                    if (_selectedFilter == 'KE' ||
                        _selectedFilter == 'KEN' ||
                        _selectedFilter == 'KENYA') {
                      filteredItems = allEntries.where((e) {
                        final c = (e.value['country'] as String? ?? 'XX')
                            .toUpperCase()
                            .trim();
                        return c == 'KE' || c == 'KEN' || c == 'KENYA';
                      }).toList();
                    } else if (_selectedFilter != 'GLOBAL') {
                      filteredItems = allEntries.where((e) {
                        final c = (e.value['country'] as String? ?? 'XX')
                            .toUpperCase()
                            .trim();
                        return c == _selectedFilter;
                      }).toList();
                    }

                    filteredItems.sort((a, b) {
                      final aMap = Map<dynamic, dynamic>.from(a.value as Map);
                      final bMap = Map<dynamic, dynamic>.from(b.value as Map);

                      final aStreak = (aMap['streak'] as num?)?.toInt() ?? 0;
                      final bStreak = (bMap['streak'] as num?)?.toInt() ?? 0;
                      if (bStreak != aStreak) return bStreak.compareTo(aStreak);

                      final aActive = aMap['active'] == true ? 1 : 0;
                      final bActive = bMap['active'] == true ? 1 : 0;
                      if (bActive != aActive) return bActive.compareTo(aActive);

                      return PulseAnalyticsService.extractNickname(aMap)
                          .compareTo(
                              PulseAnalyticsService.extractNickname(bMap));
                    });

                    final syncProvider = context.watch<SyncProvider>();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildFilterChips(
                          countryCounts,
                          allEntries.length,
                          syncProvider,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        if (filteredItems.isEmpty)
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(40),
                              child: Column(
                                children: [
                                  Container(
                                    width: 64,
                                    height: 64,
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceRaised
                                          .withValues(alpha: 0.65),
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
                                    'No members in $_selectedFilter yet.',
                                    style: textTheme.bodyMedium,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          )
                        else ...[
                          if (filteredItems.length >= 3) ...[
                            _buildPodium(filteredItems),
                            const SizedBox(height: AppSpacing.xl),
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: filteredItems.length - 3,
                              itemBuilder: (context, i) {
                                final index = i + 3;
                                final entry = filteredItems[index];
                                final userId = entry.key;
                                final user = entry.value;
                                final isMe = userId == _myDeviceId;
                                final countryCode =
                                    (user['country'] as String? ?? 'XX')
                                        .toUpperCase();
                                final tagline =
                                    user['tagline'] as String? ?? '';
                                final isActive = user['active'] == true;
                                final streak =
                                    (user['streak'] as num?)?.toInt() ?? 0;

                                return _buildRankRow(
                                  rank: index + 1,
                                  user: user,
                                  userId: userId,
                                  isMe: isMe,
                                  countryCode: countryCode,
                                  tagline: tagline,
                                  isActive: isActive,
                                  streak: streak,
                                  index: index,
                                );
                              },
                            ),
                          ] else ...[
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: filteredItems.length,
                              itemBuilder: (context, i) {
                                final entry = filteredItems[i];
                                final userId = entry.key;
                                final user = entry.value;
                                final isMe = userId == _myDeviceId;
                                final countryCode =
                                    (user['country'] as String? ?? 'XX')
                                        .toUpperCase();
                                final tagline =
                                    user['tagline'] as String? ?? '';
                                final isActive = user['active'] == true;
                                final streak =
                                    (user['streak'] as num?)?.toInt() ?? 0;

                                return _buildRankRow(
                                  rank: i + 1,
                                  user: user,
                                  userId: userId,
                                  isMe: isMe,
                                  countryCode: countryCode,
                                  tagline: tagline,
                                  isActive: isActive,
                                  streak: streak,
                                  index: i,
                                );
                              },
                            ),
                          ],
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPodium(List<dynamic> items) {
    final first = items[0];
    final second = items[1];
    final third = items[2];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: _buildPodiumColumn(
            rank: 2,
            entry: second,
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
            entry: first,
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
            entry: third,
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
    required dynamic entry,
    required double pillarHeight,
    required Color ringColor,
    required List<Color> pillarGrad,
    required Color numColor,
    bool hasCrown = false,
  }) {
    final userMap = Map<dynamic, dynamic>.from(entry.value as Map);
    final userId = entry.key;
    final isMe = userId == _myDeviceId;
    final handle = PulseAnalyticsService.extractNickname(userMap);
    final tagline = userMap['tagline'] as String? ?? '';
    final isActive = userMap['active'] == true;
    final streak = (userMap['streak'] as num?)?.toInt() ?? 0;

    return Column(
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
              width: rank == 1 ? 62 : 52,
              height: rank == 1 ? 62 : 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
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
              child: Center(
                child: Text(
                  handle.isNotEmpty ? handle[0].toUpperCase() : '?',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: rank == 1 ? 24 : 20,
                  ),
                ),
              ),
            ),
            if (isActive)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(
                    color: AppColors.online,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.deepNavy,
                      width: 2,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 7),
        Text(
          handle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          '${streak}d 🔥',
          style: const TextStyle(
            color: AppColors.orangeAccent,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        if (tagline.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2, left: 4, right: 4),
            child: Text(
              '"$tagline"',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 10,
                fontStyle: FontStyle.italic,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        if (isMe)
          Container(
            margin: const EdgeInsets.only(top: 3),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.cyanAccent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              'YOU',
              style: TextStyle(
                color: AppColors.cyanAccent,
                fontSize: 9,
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
    );
  }

  Widget _buildRankRow({
    required int rank,
    required dynamic user,
    required String userId,
    required bool isMe,
    required String countryCode,
    required String tagline,
    required bool isActive,
    required int streak,
    required int index,
  }) {
    final userMap = Map<dynamic, dynamic>.from(user as Map);
    final handle = PulseAnalyticsService.extractNickname(userMap);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: PremiumGradientCard(
        category: isMe
            ? PremiumCardCategory.spotlightTeal
            : PremiumCardCategory.gaming,
        waveVariant: index,
        borderRadius: AppRadii.cardSmall,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        borderOpacity: isMe ? 0.50 : 0.18,
        shadowOpacity: isMe ? 0.16 : 0.08,
        enableGlassMosaic: false,
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Text(
                '#$rank',
                style: TextStyle(
                  color: isMe ? AppColors.cyanAccent : AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isMe
                    ? AppColors.cyanAccent.withValues(alpha: 0.20)
                    : _avatarColor(handle, rank).withValues(alpha: 0.22),
                border: Border.all(
                  color: isMe
                      ? AppColors.cyanAccent.withValues(alpha: 0.65)
                      : _avatarColor(handle, rank).withValues(alpha: 0.40),
                  width: 1.2,
                ),
              ),
              child: Center(
                child: Text(
                  handle.isNotEmpty ? handle[0].toUpperCase() : '?',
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          handle,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                          overflow: TextOverflow.ellipsis,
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
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            countryCode,
                            style: const TextStyle(
                              color: AppColors.cyanAccent,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (tagline.isNotEmpty)
                        Flexible(
                          child: Text(
                            '"$tagline"',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        )
                      else
                        const Text(
                          'No slogan set',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      if (isActive) ...[
                        const SizedBox(width: 8),
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: AppColors.online,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'Online',
                          style: TextStyle(
                            color: AppColors.online,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (streak > 0)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.orangeAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.orangeAccent.withValues(alpha: 0.26),
                  ),
                ),
                child: Text(
                  '${streak}d 🔥',
                  style: const TextStyle(
                    color: AppColors.orangeAccent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Color _avatarColor(String handle, int rank) {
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

  Widget _buildSpotlightHeader() {
    return PremiumGradientCard(
      category: PremiumCardCategory.art,
      waveVariant: 0,
      borderRadius: AppRadii.card,
      padding: const EdgeInsets.all(18),
      enablePressScale: false,
      shadowOpacity: 0.14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.roseSoft.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.roseSoft.withValues(alpha: 0.24),
                  ),
                ),
                child: const Icon(
                  Icons.rocket_launch_rounded,
                  color: AppColors.roseSoft,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DAILY SPOTLIGHT',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Featured on the home screen',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SquadPressable(
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (_) =>
                        const ChampionSpotlightDialog(initialRank: 1),
                  );
                },
                semanticLabel: 'Book a spotlight',
                pressedScale: 0.95,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    gradient: AppColors.goldGradient,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                  child: const Text(
                    'Book',
                    style: TextStyle(
                      color: AppColors.onAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            "Feature your project, music, or game at the top of the app and Explore tab for 24 hours!",
            style: TextStyle(
              color: AppColors.textSecondary.withValues(alpha: 0.92),
              fontSize: 12.5,
              height: 1.42,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips(
    Map<String, int> countryCounts,
    int totalFetchedUsers,
    SyncProvider syncProvider,
  ) {
    final bool isGlobal = _selectedFilter == 'GLOBAL';
    final bool isKenya = _selectedFilter == 'KE' ||
        _selectedFilter == 'KEN' ||
        _selectedFilter == 'KENYA';

    final int globalDisplayCount = syncProvider.memberCount > 0
        ? syncProvider.memberCount
        : totalFetchedUsers;
    final int kenyaFetchedCount = countryCounts.entries
        .where((e) => e.key == 'KE' || e.key == 'KEN' || e.key == 'KENYA')
        .fold<int>(0, (sum, e) => sum + e.value);
    final int kenyaDisplayCount = syncProvider.kenyaMemberCount > 0
        ? syncProvider.kenyaMemberCount
        : kenyaFetchedCount;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildFilterChip(
            label: 'Global ($globalDisplayCount)',
            icon: Icons.public_rounded,
            selected: isGlobal,
            onTap: () {
              setState(() => _selectedFilter = 'GLOBAL');
            },
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Kenya ($kenyaDisplayCount)',
            icon: Icons.flag_rounded,
            selected: isKenya,
            onTap: () {
              setState(() => _selectedFilter = 'KE');
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: AppMotion.reduceMotion(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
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
