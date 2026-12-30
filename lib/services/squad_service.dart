import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'live_write.dart';

/// One member inside a squad.
class SquadMember {
  final String uid;
  final String handle;
  final int streak;
  final int joinedAt;

  /// Date key (yyyy-MM-dd) of the last squad check-in, or empty.
  final String lastCheckIn;

  const SquadMember({
    required this.uid,
    required this.handle,
    required this.streak,
    required this.joinedAt,
    this.lastCheckIn = '',
  });
}

/// One cheer sent to a squad today.
class SquadCheer {
  final String fromUid;
  final String fromHandle;
  final String emoji;
  final String date;
  final int createdAt;

  const SquadCheer({
    required this.fromUid,
    required this.fromHandle,
    required this.emoji,
    required this.date,
    required this.createdAt,
  });

  Map<String, dynamic> toRaw() => <String, dynamic>{
    'fromUid': fromUid,
    'fromHandle': fromHandle,
    'emoji': emoji,
    'date': date,
    'createdAt': createdAt,
  };

  static SquadCheer fromRaw(Map<dynamic, dynamic> raw) {
    final String handle = raw['fromHandle']?.toString().trim() ?? '';
    return SquadCheer(
      fromUid: raw['fromUid']?.toString() ?? '',
      fromHandle: handle.isEmpty ? 'Member' : handle,
      emoji: raw['emoji']?.toString() ?? '🔥',
      date: raw['date']?.toString() ?? '',
      createdAt: raw['createdAt'] is num
          ? (raw['createdAt'] as num).toInt()
          : 0,
    );
  }
}

/// A small team with a shared streak, a weekly check-in goal and a rank.
class Squad {
  final String id;
  final String name;

  /// A short alias the crew goes by on the leaderboard. Empty when not set.
  final String nickname;
  final String code;
  final String ownerUid;
  final int streak;
  final int weekCount;
  final int weeklyGoal;
  final String weekKey;
  final String lastActiveDate;
  final int createdAt;
  final List<SquadMember> members;

  const Squad({
    required this.id,
    required this.name,
    required this.nickname,
    required this.code,
    required this.ownerUid,
    required this.streak,
    required this.weekCount,
    required this.weeklyGoal,
    required this.weekKey,
    required this.lastActiveDate,
    required this.createdAt,
    required this.members,
  });

  /// Weekly check-ins for the week that contains [day]. A new week starts at 0.
  int weekCountFor(DateTime day) =>
      weekKey == SquadService.weekKeyOf(day) ? weekCount : 0;

  double weeklyProgress(DateTime day) {
    if (weeklyGoal <= 0) return 0;
    return (weekCountFor(day) / weeklyGoal).clamp(0.0, 1.0);
  }

  factory Squad.fromRaw(String id, Map<dynamic, dynamic> raw) {
    final String owner = raw['ownerUid']?.toString() ?? '';
    final List<SquadMember> memberList = <SquadMember>[];
    final dynamic rawMembers = raw['members'];
    if (rawMembers is Map) {
      rawMembers.forEach((dynamic key, dynamic value) {
        if (value is! Map) return;
        final String handle = value['handle']?.toString().trim() ?? '';
        memberList.add(
          SquadMember(
            uid: key.toString(),
            handle: handle.isEmpty ? 'Squad Member' : handle,
            streak: _toInt(value['streak']),
            joinedAt: _toInt(value['joinedAt']),
            lastCheckIn: value['lastCheckIn']?.toString() ?? '',
          ),
        );
      });
    }
    memberList.sort((SquadMember a, SquadMember b) {
      if (a.uid == owner) return -1;
      if (b.uid == owner) return 1;
      final int byStreak = b.streak.compareTo(a.streak);
      if (byStreak != 0) return byStreak;
      return a.handle.toLowerCase().compareTo(b.handle.toLowerCase());
    });
    return Squad(
      id: id,
      name: (raw['name']?.toString().trim().isNotEmpty ?? false)
          ? raw['name'].toString().trim()
          : 'Squad',
      nickname: SquadService.cleanNickname(raw['nickname']),
      code: raw['code']?.toString() ?? '',
      ownerUid: owner,
      streak: _toInt(raw['streak']),
      weekCount: _toInt(raw['weekCount']),
      weeklyGoal: _toInt(raw['weeklyGoal']) > 0 ? _toInt(raw['weeklyGoal']) : 7,
      weekKey: raw['weekKey']?.toString() ?? '',
      lastActiveDate: raw['lastActiveDate']?.toString() ?? '',
      createdAt: _toInt(raw['createdAt']),
      members: memberList,
    );
  }

  static int _toInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  /// Serialises the squad for the local cache.
  Map<String, dynamic> toRaw() => <String, dynamic>{
    'name': name,
    if (nickname.isNotEmpty) 'nickname': nickname,
    'code': code,
    'ownerUid': ownerUid,
    'streak': streak,
    'weekCount': weekCount,
    'weeklyGoal': weeklyGoal,
    'weekKey': weekKey,
    'lastActiveDate': lastActiveDate,
    'createdAt': createdAt,
    'members': <String, dynamic>{
      for (final SquadMember member in members)
        member.uid: <String, dynamic>{
          'handle': member.handle,
          'streak': member.streak,
          'joinedAt': member.joinedAt,
          'lastCheckIn': member.lastCheckIn,
        },
    },
  };
}

/// Squad Up: teams of 2 to 6 members with a shared streak and weekly goal.
///
/// Data layout:
/// - `squads/{squadId}` the squad and its inline member list
/// - `squad_codes/{CODE}` the squad id for each join code
/// - `squad_members/{uid}` the squad id for each member
/// - `squad_cheers/{squadId}/{uid}` one cheer per member per day
class SquadService {
  SquadService._();

  static final SquadService instance = SquadService._();

  final DatabaseReference _db = FirebaseDatabase.instance.ref();

  static const int maxMembers = 6;
  static const int maxNickname = 20;
  static const List<int> goalOptions = <int>[7, 14, 21];
  static const List<String> cheerEmojis = <String>['🔥', '💪', '🎉', '✨', '👏'];

  /// Local cache lifetime. Saved squad data shows at once, then refreshes.
  static const Duration cacheTtl = Duration(hours: 24);
  static const String _rankCacheKey = 'squad_ranking_v1';
  static final Map<String, String> _checkInDone = <String, String>{};
  static final Map<String, Future<void>> _checkInActive =
      <String, Future<void>>{};
  static final Map<String, String> _checkInActiveFp = <String, String>{};

  static String _myIdKey(String uid) => 'squad_my_id_v1_$uid';
  static String _squadKey(String squadId) => 'squad_doc_v1_$squadId';
  static String _cheersKey(String squadId, String date) =>
      'squad_cheers_v1_${squadId}_$date';

  Future<void> _writeCache(String key, Object? data) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        key,
        jsonEncode(<String, Object?>{
          'ts': DateTime.now().millisecondsSinceEpoch,
          'data': data,
        }),
      );
    } catch (_) {}
  }

  Future<Object?> _readCache(String key) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return null;
      final dynamic decoded = json.decode(raw);
      if (decoded is! Map) return null;
      final dynamic ts = decoded['ts'];
      if (ts is! num) return null;
      final int ageMs = DateTime.now().millisecondsSinceEpoch - ts.toInt();
      if (ageMs > cacheTtl.inMilliseconds) return null;
      return decoded['data'];
    } catch (_) {
      return null;
    }
  }

  Future<void> _clearSquadCaches({
    required String uid,
    required String squadId,
  }) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String cheersPrefix = 'squad_cheers_v1_${squadId}_';
      final List<String> keys = prefs
          .getKeys()
          .where(
            (String key) =>
                key == _myIdKey(uid) ||
                key == _squadKey(squadId) ||
                key.startsWith(cheersPrefix),
          )
          .toList();
      for (final String key in keys) {
        await prefs.remove(key);
      }
    } catch (_) {}
  }

  static String dateKey(DateTime day) {
    final String month = day.month.toString().padLeft(2, '0');
    final String date = day.day.toString().padLeft(2, '0');
    return '${day.year}-$month-$date';
  }

  /// Monday date key of the week that contains [day].
  static String weekKeyOf(DateTime day) {
    final DateTime monday = DateTime(
      day.year,
      day.month,
      day.day,
    ).subtract(Duration(days: day.weekday - 1));
    return dateKey(monday);
  }

  static String normalizeCode(String code) =>
      code.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  /// Collapses extra spaces in a nickname. Missing values become an empty
  /// string, which means the squad has no nickname.
  static String cleanNickname(dynamic value) =>
      (value?.toString() ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();

  static void _checkNickname(String nickname) {
    if (nickname.isEmpty) return;
    if (nickname.length < 2 || nickname.length > maxNickname) {
      throw ArgumentError(
        'Squad nickname must be 2 to $maxNickname characters.',
      );
    }
  }

  String _randomCode() {
    const String alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final Random rng = Random();
    String code = '';
    for (int i = 0; i < 6; i++) {
      code += alphabet[rng.nextInt(alphabet.length)];
    }
    return code;
  }

  Future<String> _uniqueCode() async {
    for (int attempt = 0; attempt < 8; attempt++) {
      final String code = _randomCode();
      try {
        final DataSnapshot snap = await _db
            .child('squad_codes')
            .child(code)
            .get();
        if (!snap.exists || snap.value == null) return code;
      } catch (_) {
        return code;
      }
    }
    return _randomCode();
  }

  // ---------------------------------------------------------------------------
  // Streams
  // ---------------------------------------------------------------------------

  Stream<String?> mySquadIdStream(String uid) async* {
    final Object? cached = await _readCache(_myIdKey(uid));
    if (cached is String) {
      yield cached.isEmpty ? null : cached;
    }
    yield* _db.child('squad_members').child(uid).onValue.map((DatabaseEvent e) {
      final dynamic value = e.snapshot.value;
      final String id = value?.toString().trim() ?? '';
      unawaited(_writeCache(_myIdKey(uid), id));
      return id.isEmpty ? null : id;
    });
  }

  Stream<Squad?> squadStream(String squadId) async* {
    final Object? cached = await _readCache(_squadKey(squadId));
    if (cached is Map) {
      try {
        yield Squad.fromRaw(squadId, Map<dynamic, dynamic>.from(cached));
      } catch (_) {}
    }
    yield* _db.child('squads').child(squadId).onValue.map((DatabaseEvent e) {
      final dynamic raw = e.snapshot.value;
      if (raw is! Map) {
        unawaited(_writeCache(_squadKey(squadId), null));
        return null;
      }
      final Squad squad = Squad.fromRaw(squadId, raw);
      unawaited(_writeCache(_squadKey(squadId), squad.toRaw()));
      return squad;
    });
  }

  Stream<List<SquadCheer>> todayCheersStream(String squadId) async* {
    final String today = dateKey(DateTime.now());
    final String key = _cheersKey(squadId, today);
    final Object? cached = await _readCache(key);
    if (cached is List) {
      final List<SquadCheer> saved = <SquadCheer>[];
      for (final dynamic item in cached) {
        if (item is Map) {
          final SquadCheer cheer = SquadCheer.fromRaw(item);
          if (cheer.date == today) saved.add(cheer);
        }
      }
      if (saved.isNotEmpty) yield saved;
    }
    yield* _db.child('squad_cheers').child(squadId).onValue.map((
      DatabaseEvent e,
    ) {
      final List<SquadCheer> cheers = <SquadCheer>[];
      final dynamic raw = e.snapshot.value;
      if (raw is Map) {
        raw.forEach((dynamic key, dynamic value) {
          if (value is! Map) return;
          if (value['date']?.toString() != today) return;
          final String handle = value['fromHandle']?.toString().trim() ?? '';
          cheers.add(
            SquadCheer(
              fromUid: value['fromUid']?.toString() ?? key.toString(),
              fromHandle: handle.isEmpty ? 'Member' : handle,
              emoji: value['emoji']?.toString() ?? '🔥',
              date: today,
              createdAt: value['createdAt'] is num
                  ? (value['createdAt'] as num).toInt()
                  : 0,
            ),
          );
        });
      }
      cheers.sort(
        (SquadCheer a, SquadCheer b) => b.createdAt.compareTo(a.createdAt),
      );
      unawaited(
        _writeCache(
          key,
          cheers.map((SquadCheer c) => c.toRaw()).toList(),
        ),
      );
      return cheers;
    });
  }

  Stream<List<Squad>> rankingStream() async* {
    final Object? cached = await _readCache(_rankCacheKey);
    if (cached is List) {
      final List<Squad> saved = <Squad>[];
      for (final dynamic item in cached) {
        if (item is Map) {
          try {
            saved.add(Squad.fromRaw(item['id']?.toString() ?? '', item));
          } catch (_) {}
        }
      }
      if (saved.isNotEmpty) yield saved;
    }
    yield* _db
        .child('squads')
        .orderByChild('streak')
        .limitToLast(100)
        .onValue
        .map((DatabaseEvent e) {
      final List<Squad> squads = <Squad>[];
      final dynamic raw = e.snapshot.value;
      if (raw is Map) {
        raw.forEach((dynamic key, dynamic value) {
          if (value is! Map) return;
          squads.add(Squad.fromRaw(key.toString(), value));
        });
      }
      final String currentWeek = weekKeyOf(DateTime.now());
      squads.sort((Squad a, Squad b) {
        final int byStreak = b.streak.compareTo(a.streak);
        if (byStreak != 0) return byStreak;
        final int aWeek = a.weekKey == currentWeek ? a.weekCount : 0;
        final int bWeek = b.weekKey == currentWeek ? b.weekCount : 0;
        final int byWeek = bWeek.compareTo(aWeek);
        if (byWeek != 0) return byWeek;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      unawaited(
        _writeCache(
          _rankCacheKey,
          squads
              .map(
                (Squad s) => <String, dynamic>{
                  'id': s.id,
                  ...s.toRaw(),
                },
              )
              .toList(),
        ),
      );
      return squads;
    });
  }

  // ---------------------------------------------------------------------------
  // Writes
  // ---------------------------------------------------------------------------

  Future<String> createSquad({
    required String uid,
    required String handle,
    required int streak,
    required String name,
    required int weeklyGoal,
    String nickname = '',
  }) async {
    final String cleanName = name.trim();
    if (cleanName.length < 3 || cleanName.length > 24) {
      throw ArgumentError('Squad name must be 3 to 24 characters.');
    }
    final String cleanNick = cleanNickname(nickname);
    _checkNickname(cleanNick);
    final int safeGoal = goalOptions.contains(weeklyGoal)
        ? weeklyGoal
        : goalOptions.first;
    final String cleanHandle = handle.trim().isEmpty
        ? 'Squad Member'
        : handle.trim();

    final String? squadId = _db.child('squads').push().key;
    if (squadId == null) {
      throw StateError('Could not create the squad. Try again.');
    }
    final String code = await _uniqueCode();
    final DateTime now = DateTime.now();
    final String today = dateKey(now);
    final String week = weekKeyOf(now);
    final int nowMs = now.millisecondsSinceEpoch;

    // One squad per member. Build the new squad first, so a failed write never
    // takes away the squad the member already has.
    try {
      await _db.child('squads').child(squadId).set(<String, dynamic>{
        'name': cleanName,
        if (cleanNick.isNotEmpty) 'nickname': cleanNick,
        'code': code,
        'ownerUid': uid,
        'createdAt': nowMs,
        'streak': 1,
        'lastActiveDate': today,
        'weekKey': week,
        'weekCount': 1,
        'weeklyGoal': safeGoal,
        'members': <String, dynamic>{
          uid: <String, dynamic>{
            'handle': cleanHandle,
            'streak': streak,
            'joinedAt': nowMs,
            'lastCheckIn': today,
          },
        },
      });
      await _db.child('squad_codes').child(code).set(squadId);
    } catch (error) {
      // Best-effort clean up so no half-built squad stays on the board.
      try {
        await _db.root.update(<String, dynamic>{
          'squads/$squadId': null,
          'squad_codes/$code': null,
        });
      } catch (_) {}
      rethrow;
    }

    await _leavePrevious(uid: uid, keepSquadId: squadId);
    await _db.child('squad_members').child(uid).set(squadId);
    return squadId;
  }

  Future<String> joinSquad({
    required String code,
    required String uid,
    required String handle,
    required int streak,
  }) async {
    final String cleanCode = normalizeCode(code);
    if (cleanCode.length != 6) {
      throw ArgumentError('Enter the 6-character squad code.');
    }
    final DataSnapshot codeSnap = await _db
        .child('squad_codes')
        .child(cleanCode)
        .get();
    final String squadId = codeSnap.value?.toString().trim() ?? '';
    if (squadId.isEmpty) {
      throw StateError('No squad found with that code.');
    }

    final DataSnapshot squadSnap = await _db
        .child('squads')
        .child(squadId)
        .get();
    if (!squadSnap.exists || squadSnap.value is! Map) {
      // Clear the stale code so the same code can be reused later.
      try {
        await _db.child('squad_codes').child(cleanCode).remove();
      } catch (_) {}
      throw StateError(
        'That squad code is old. Ask your friend for a new code.',
      );
    }
    final DataSnapshot prevSnap = await _db
        .child('squad_members')
        .child(uid)
        .get();
    final String previous = prevSnap.value?.toString().trim() ?? '';
    if (previous == squadId) {
      await recordDailyCheckIn(uid: uid, handle: handle, streak: streak);
      return squadId;
    }

    // Check the room before we touch anything, so a full squad gives a clear
    // message and never costs the member their current squad.
    final Map<dynamic, dynamic> knownMembers =
        (squadSnap.value as Map)['members'] is Map
        ? (squadSnap.value as Map)['members'] as Map
        : const <dynamic, dynamic>{};
    if (!knownMembers.containsKey(uid) && knownMembers.length >= maxMembers) {
      throw StateError('This squad is full (6 members max).');
    }

    final String cleanHandle = handle.trim().isEmpty
        ? 'Squad Member'
        : handle.trim();
    final int nowMs = DateTime.now().millisecondsSinceEpoch;
    final TransactionResult result = await _db
        .child('squads')
        .child(squadId)
        .runTransaction((Object? value) {
          if (value == null || value is! Map) return Transaction.abort();
          final Map<String, dynamic> map = Map<String, dynamic>.from(value);
          final Map<String, dynamic> members = map['members'] is Map
              ? Map<String, dynamic>.from(map['members'] as Map)
              : <String, dynamic>{};
          if (members.containsKey(uid)) return Transaction.success(map);
          if (members.length >= maxMembers) return Transaction.abort();
          members[uid] = <String, dynamic>{
            'handle': cleanHandle,
            'streak': streak,
            'joinedAt': nowMs,
            'lastCheckIn': dateKey(DateTime.now()),
          };
          map['members'] = members;
          return Transaction.success(map);
        });
    if (!result.committed) {
      throw StateError(
        'Could not join this squad. Check the code and try again.',
      );
    }

    // Only now that the member is in the new squad, leave the old one.
    await _leavePrevious(
      uid: uid,
      keepSquadId: squadId,
      knownPrevious: previous,
    );
    await _db.child('squad_members').child(uid).set(squadId);
    await recordDailyCheckIn(
      uid: uid,
      handle: cleanHandle,
      streak: streak,
      squadId: squadId,
    );
    return squadId;
  }

  /// Leaves whichever squad the member belonged to, unless it is [keepSquadId].
  Future<void> _leavePrevious({
    required String uid,
    required String keepSquadId,
    String? knownPrevious,
  }) async {
    String previous = knownPrevious?.trim() ?? '';
    if (knownPrevious == null) {
      final DataSnapshot prevSnap = await _db
          .child('squad_members')
          .child(uid)
          .get();
      previous = prevSnap.value?.toString().trim() ?? '';
    }
    if (previous.isEmpty || previous == keepSquadId) return;
    try {
      await _leaveKnownSquad(uid: uid, squadId: previous);
    } catch (error) {
      debugPrint('SYSLOG: Squad leave-old skipped: $error');
    }
  }

  Future<void> leaveSquad({required String uid}) async {
    final DataSnapshot memberSnap = await _db
        .child('squad_members')
        .child(uid)
        .get();
    final String squadId = memberSnap.value?.toString().trim() ?? '';
    if (squadId.isEmpty) return;
    await _leaveKnownSquad(uid: uid, squadId: squadId);
  }

  Future<void> _leaveKnownSquad({
    required String uid,
    required String squadId,
  }) {
    Map<String, dynamic>? revertUpdates;
    return liveWrite(
      (LiveWriteGuard guard) async {
        final Map<String, dynamic> updates = <String, dynamic>{
          'squad_members/$uid': null,
        };
        final Map<String, dynamic> undo = <String, dynamic>{
          'squad_members/$uid': squadId,
        };

        final DataSnapshot squadSnap = await _db
            .child('squads')
            .child(squadId)
            .get();
        if (squadSnap.exists && squadSnap.value is Map) {
          final Map<String, dynamic> data = Map<String, dynamic>.from(
            squadSnap.value as Map,
          );
          final Map<String, dynamic> members = data['members'] is Map
              ? Map<String, dynamic>.from(data['members'] as Map)
              : <String, dynamic>{};
          members.remove(uid);
          final String code = data['code']?.toString().trim() ?? '';
          final DataSnapshot cheersSnap = await _db
              .child('squad_cheers')
              .child(squadId)
              .get();
          undo['squads/$squadId'] = data;
          undo['squad_cheers/$squadId'] = cheersSnap.exists
              ? Map<String, dynamic>.from(cheersSnap.value as Map)
              : null;
          if (members.isEmpty) {
            updates['squads/$squadId'] = null;
            updates['squad_cheers/$squadId'] = null;
            if (code.isNotEmpty) {
              updates['squad_codes/$code'] = null;
              undo['squad_codes/$code'] = squadId;
            }
          } else {
            updates['squads/$squadId/members/$uid'] = null;
            updates['squad_cheers/$squadId/$uid'] = null;
            if (data['ownerUid']?.toString() == uid) {
              updates['squads/$squadId/ownerUid'] = members.keys.first;
            }
          }
        }
        guard.ensureActive();
        revertUpdates = undo;
        await _db.root.update(updates);
        unawaited(_clearSquadCaches(uid: uid, squadId: squadId));
      },
      revert: () async {
        final Map<String, dynamic>? undo = revertUpdates;
        if (undo != null) await _db.root.update(undo);
      },
    );
  }

  /// Updates the member's handle, streak and the shared squad streak.
  /// Safe to call on every app open. Each member counts once per day.
  Future<void> recordDailyCheckIn({
    required String uid,
    required String handle,
    required int streak,
    String? squadId,
  }) async {
    try {
      final DateTime now = DateTime.now();
      final String today = dateKey(now);
      final String week = weekKeyOf(now);
      final String cleanHandle = handle.trim().isEmpty
          ? 'Squad Member'
          : handle.trim();
      String resolvedSquadId = squadId?.trim() ?? '';
      if (resolvedSquadId.isEmpty) {
        final DataSnapshot memberSnap = await _db
            .child('squad_members')
            .child(uid)
            .get();
        resolvedSquadId = memberSnap.value?.toString().trim() ?? '';
      }
      if (resolvedSquadId.isEmpty) return;

      final String fingerprint =
          '$resolvedSquadId|$today|$week|$cleanHandle|$streak';
      if (_checkInDone[uid] == fingerprint) return;
      final Future<void>? active = _checkInActive[uid];
      if (active != null && _checkInActiveFp[uid] == fingerprint) {
        await active;
        return;
      }

      final int nowMs = now.millisecondsSinceEpoch;
      final String targetSquadId = resolvedSquadId;
      final Future<void> task = () async {
        final TransactionResult result = await _db
            .child('squads')
            .child(targetSquadId)
            .runTransaction((Object? value) {
              if (value == null || value is! Map) return Transaction.abort();
              final Map<String, dynamic> map = Map<String, dynamic>.from(
                value,
              );
              final Map<String, dynamic> members = map['members'] is Map
                  ? Map<String, dynamic>.from(map['members'] as Map)
                  : <String, dynamic>{};
              if (!members.containsKey(uid)) return Transaction.abort();

              final Map<String, dynamic> previous = members[uid] is Map
                  ? Map<String, dynamic>.from(members[uid] as Map)
                  : <String, dynamic>{};
              final int joinedAt = previous['joinedAt'] is num
                  ? (previous['joinedAt'] as num).toInt()
                  : nowMs;
              members[uid] = <String, dynamic>{
                'handle': cleanHandle,
                'streak': streak,
                'joinedAt': joinedAt,
                'lastCheckIn': today,
              };
              map['members'] = members;

              final String last = map['lastActiveDate']?.toString() ?? '';
              if (last != today) {
                int nextStreak = 1;
                if (last.isNotEmpty) {
                  final DateTime? prevDate = DateTime.tryParse(last);
                  if (prevDate != null) {
                    final int gap = DateTime(now.year, now.month, now.day)
                        .difference(
                          DateTime(
                            prevDate.year,
                            prevDate.month,
                            prevDate.day,
                          ),
                        )
                        .inDays;
                    if (gap == 1) {
                      final int current = map['streak'] is num
                          ? (map['streak'] as num).toInt()
                          : 0;
                      nextStreak = current + 1;
                    }
                  }
                }
                map['streak'] = nextStreak;
                map['lastActiveDate'] = today;
                final int count =
                    (map['weekKey']?.toString() == week &&
                        map['weekCount'] is num)
                    ? (map['weekCount'] as num).toInt()
                    : 0;
                map['weekKey'] = week;
                map['weekCount'] = count + 1;
              }
              return Transaction.success(map);
            });
        if (result.committed) _checkInDone[uid] = fingerprint;
      }();
      _checkInActive[uid] = task;
      _checkInActiveFp[uid] = fingerprint;
      try {
        await task;
      } finally {
        if (identical(_checkInActive[uid], task)) {
          _checkInActive.remove(uid);
          _checkInActiveFp.remove(uid);
        }
      }
    } catch (error) {
      debugPrint('SYSLOG: Squad check-in skipped: $error');
    }
  }

  /// Owner-only: change the squad name, nickname and weekly check-in goal.
  Future<void> updateSquad({
    required String squadId,
    required String uid,
    required String name,
    required int weeklyGoal,
    String nickname = '',
  }) async {
    final String cleanName = name.trim();
    if (cleanName.length < 3 || cleanName.length > 24) {
      throw ArgumentError('Squad name must be 3 to 24 characters.');
    }
    final String cleanNick = cleanNickname(nickname);
    _checkNickname(cleanNick);
    final int safeGoal = goalOptions.contains(weeklyGoal)
        ? weeklyGoal
        : goalOptions.first;
    final DataSnapshot snap = await _db.child('squads').child(squadId).get();
    if (!snap.exists || snap.value is! Map) {
      throw StateError('This squad no longer exists.');
    }
    final dynamic raw = snap.value;
    if (raw is Map && raw['ownerUid']?.toString() != uid) {
      throw StateError('Only the squad captain can edit the squad.');
    }
    await _db.child('squads').child(squadId).update(<String, dynamic>{
      'name': cleanName,
      'nickname': cleanNick.isEmpty ? null : cleanNick,
      'weeklyGoal': safeGoal,
    });
  }

  /// Owner-only: remove another member from the squad.
  Future<void> removeMember({
    required String squadId,
    required String uid,
    required String memberUid,
  }) async {
    if (uid == memberUid) {
      throw ArgumentError('Use leave to remove yourself.');
    }
    final DataSnapshot snap = await _db.child('squads').child(squadId).get();
    if (!snap.exists || snap.value is! Map) {
      throw StateError('This squad no longer exists.');
    }
    final dynamic raw = snap.value;
    if (raw is! Map) {
      throw StateError('This squad no longer exists.');
    }
    if (raw['ownerUid']?.toString() != uid) {
      throw StateError('Only the squad captain can remove members.');
    }
    final Map<dynamic, dynamic> members = raw['members'] is Map
        ? raw['members'] as Map
        : const <dynamic, dynamic>{};
    if (!members.containsKey(memberUid)) return;

    final Map<String, dynamic> updates = <String, dynamic>{
      'squads/$squadId/members/$memberUid': null,
      'squad_cheers/$squadId/$memberUid': null,
    };
    final DataSnapshot memberSnap = await _db
        .child('squad_members')
        .child(memberUid)
        .get();
    if (memberSnap.value?.toString() == squadId) {
      updates['squad_members/$memberUid'] = null;
    }
    await _db.root.update(updates);
  }

  Future<void> cheerSquad({
    required String squadId,
    required String uid,
    required String handle,
    required String emoji,
  }) async {
    final DateTime now = DateTime.now();
    final String cleanHandle = handle.trim().isEmpty
        ? 'Squad Member'
        : handle.trim();
    final String safeEmoji = cheerEmojis.contains(emoji) ? emoji : '🔥';
    final DatabaseReference cheerRef = _db
        .child('squad_cheers')
        .child(squadId)
        .child(uid);
    await liveWrite((LiveWriteGuard guard) async {
      guard.ensureActive();
      await cheerRef.set(<String, dynamic>{
        'fromUid': uid,
        'fromHandle': cleanHandle,
        'emoji': safeEmoji,
        'date': dateKey(now),
        'createdAt': now.millisecondsSinceEpoch,
      });
    }, revert: () => cheerRef.remove());
  }
}
