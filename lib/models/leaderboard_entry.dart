import '../services/pulse_analytics_service.dart';
import '../services/quest_service.dart';
import '../services/squad_service.dart';

/// One row on the leaderboard: a whole squad, or a member without a squad.
///
/// Squads replace their members on the board, so each team takes one place.
/// Members who are not in a squad still get their own place as solo entries.
class LeaderboardEntry {
  /// Squad id for a squad entry, or the member uid for a solo entry.
  final String key;
  final bool isSquad;

  /// Squad name, or the member handle.
  final String name;

  /// Squad nickname. Always empty for solo entries.
  final String nickname;

  /// Member slogan. Always empty for squad entries.
  final String tagline;
  final int streak;
  final bool anyActive;

  /// How many members of this entry are live right now.
  final int liveCount;
  final int memberCount;
  final String country;
  final bool isMine;

  /// Squad Points from Daily Quests. Zero for squads.
  final int points;

  QuestLevel get level => QuestService.levelForPoints(points);

  const LeaderboardEntry({
    required this.key,
    required this.isSquad,
    required this.name,
    required this.nickname,
    required this.tagline,
    required this.streak,
    required this.anyActive,
    required this.liveCount,
    required this.memberCount,
    required this.country,
    required this.isMine,
    this.points = 0,
  });

  bool matchesCountry(String filter) {
    if (filter == 'GLOBAL' || filter.isEmpty) return true;
    final String wanted = filter.toUpperCase();
    final String mine = country.toUpperCase();
    if (wanted == 'KENYA') {
      return mine == 'KE' || mine == 'KEN' || mine == 'KENYA';
    }
    return mine == wanted;
  }

  /// Builds the mixed board from the `leaderboard` members and the `squads`.
  ///
  /// [myUid] marks the entry that belongs to this device so the UI can say
  /// "you". The list is sorted: streak first, then live status, then name.
  static List<LeaderboardEntry> build({
    required Map<dynamic, dynamic> members,
    required List<Squad> squads,
    required String myUid,
    Map<String, int> questPoints = const <String, int>{},
  }) {
    final Map<String, Map<dynamic, dynamic>> memberMap =
        <String, Map<dynamic, dynamic>>{};
    members.forEach((dynamic key, dynamic value) {
      if (value is! Map) return;
      final Map<dynamic, dynamic> data = Map<dynamic, dynamic>.from(value);
      if (PulseAnalyticsService.extractNickname(data).isEmpty) return;
      memberMap[key.toString()] = data;
    });

    final List<LeaderboardEntry> entries = <LeaderboardEntry>[];
    final Set<String> grouped = <String>{};

    for (final Squad squad in squads) {
      if (squad.members.isEmpty) continue;
      final Map<String, int> countryCount = <String, int>{};
      int live = 0;
      for (final SquadMember member in squad.members) {
        if (!grouped.add(member.uid)) continue;
        final Map<dynamic, dynamic>? data = memberMap[member.uid];
        if (data == null) continue;
        final String country = (data['country']?.toString() ?? '')
            .toUpperCase()
            .trim();
        if (country.isNotEmpty && country != 'XX') {
          countryCount[country] = (countryCount[country] ?? 0) + 1;
        }
        if (data['active'] == true) live++;
      }
      String country = _topCountry(countryCount);
      if (country.isEmpty && squad.ownerUid.isNotEmpty) {
        final String owner =
            (memberMap[squad.ownerUid]?['country']?.toString() ?? '')
                .toUpperCase()
                .trim();
        if (owner.isNotEmpty && owner != 'XX') country = owner;
      }
      entries.add(
        LeaderboardEntry(
          key: squad.id,
          isSquad: true,
          name: squad.name,
          nickname: squad.nickname,
          tagline: '',
          streak: squad.streak,
          anyActive: live > 0,
          liveCount: live,
          memberCount: squad.members.length,
          country: country,
          isMine:
              myUid.isNotEmpty &&
              squad.members.any((SquadMember member) => member.uid == myUid),
        ),
      );
    }

    memberMap.forEach((String uid, Map<dynamic, dynamic> data) {
      if (grouped.contains(uid)) return;
      final bool active = data['active'] == true;
      entries.add(
        LeaderboardEntry(
          key: uid,
          isSquad: false,
          name: PulseAnalyticsService.extractNickname(data),
          nickname: '',
          tagline: (data['tagline'] as String? ?? '').trim(),
          streak: data['streak'] is num ? (data['streak'] as num).toInt() : 0,
          anyActive: active,
          liveCount: active ? 1 : 0,
          memberCount: 1,
          country: (data['country']?.toString() ?? '').toUpperCase().trim(),
          isMine: uid == myUid,
          points: questPoints[uid] ?? 0,
        ),
      );
    });

    entries.sort((LeaderboardEntry a, LeaderboardEntry b) {
      final int byStreak = b.streak.compareTo(a.streak);
      if (byStreak != 0) return byStreak;
      final int byActive = (b.anyActive ? 1 : 0).compareTo(a.anyActive ? 1 : 0);
      if (byActive != 0) return byActive;
      final int byLive = b.liveCount.compareTo(a.liveCount);
      if (byLive != 0) return byLive;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return entries;
  }

  static String _topCountry(Map<String, int> counts) {
    String best = '';
    int bestCount = 0;
    counts.forEach((String country, int count) {
      if (count > bestCount ||
          (count == bestCount &&
              (best.isEmpty || country.compareTo(best) < 0))) {
        best = country;
        bestCount = count;
      }
    });
    return best;
  }
}
