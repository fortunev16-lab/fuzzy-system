import 'dart:async';
import 'dart:convert';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pulse_analytics_service.dart';

/// One small daily mission. Completing it adds Squad Points.
class QuestDef {
  final String id;
  final String title;
  final String subtitle;
  final String event;
  final int points;

  const QuestDef({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.event,
    required this.points,
  });
}

/// A level that Squad Points unlock. Levels are status only: they show next
/// to the member's name on the leaderboard. They are never money or a prize.
class QuestLevel {
  final int number;
  final String title;
  final int minPoints;

  const QuestLevel({
    required this.number,
    required this.title,
    required this.minPoints,
  });
}

/// Daily quests: three small wins each day. Progress is cached on the device
/// and saved under `quests/{uid}` in Realtime Database.
class QuestService extends ChangeNotifier {
  QuestService._();

  static final QuestService instance = QuestService._();

  static const int allDoneBonus = 15;
  static const String _prefsKey = 'quests_state_v1';
  static const int _keepDays = 14;

  /// Levels by total Squad Points. A member can earn up to 40 points a day:
  /// Regular in about 3 good days, Champion in about 10, Legend in about 25.
  static const List<QuestLevel> levels = <QuestLevel>[
    QuestLevel(number: 1, title: 'Rookie', minPoints: 0),
    QuestLevel(number: 2, title: 'Regular', minPoints: 120),
    QuestLevel(number: 3, title: 'Champion', minPoints: 400),
    QuestLevel(number: 4, title: 'Legend', minPoints: 1000),
  ];

  static QuestLevel levelForPoints(int points) {
    QuestLevel best = levels.first;
    for (final QuestLevel level in levels) {
      if (points >= level.minPoints) best = level;
    }
    return best;
  }

  /// The next level above [points], or null at the top level.
  static QuestLevel? nextLevelAfter(int points) {
    for (final QuestLevel level in levels) {
      if (points < level.minPoints) return level;
    }
    return null;
  }

  /// Check in is always part of the day. Two more rotate from the pool below.
  static const QuestDef checkInQuest = QuestDef(
    id: 'checkin',
    title: 'Check in today',
    subtitle: 'Open the app and keep your streak alive',
    event: 'checkin',
    points: 5,
  );

  static const List<QuestDef> rotatingPool = <QuestDef>[
    QuestDef(
      id: 'rate',
      title: 'Rate a project',
      subtitle: 'Give a star to something in Explore',
      event: 'rate',
      points: 10,
    ),
    QuestDef(
      id: 'share',
      title: 'Share a discovery',
      subtitle: 'Send one thing you like to a friend',
      event: 'share',
      points: 10,
    ),
    QuestDef(
      id: 'feedback',
      title: 'Tell a builder',
      subtitle: 'Leave one useful note on a project',
      event: 'feedback',
      points: 10,
    ),
    QuestDef(
      id: 'explore',
      title: 'Discover something new',
      subtitle: 'Open a spotlight in Explore',
      event: 'explore',
      points: 10,
    ),
  ];

  final DatabaseReference _db = FirebaseDatabase.instance.ref();

  bool _started = false;
  Future<void>? _starting;
  String? _uid;
  int _points = 0;
  final Map<String, Map<String, int>> _days = <String, Map<String, int>>{};

  Future<void> _writeQueue = Future<void>.value();

  bool get isStarted => _started;
  int get points => _points;

  QuestLevel get level => levelForPoints(_points);

  QuestLevel? get nextLevel => nextLevelAfter(_points);

  /// Progress from the current level to the next one, from 0 to 1.
  double get levelProgress {
    final QuestLevel current = level;
    final QuestLevel? next = nextLevel;
    if (next == null) return 1;
    final int span = next.minPoints - current.minPoints;
    if (span <= 0) return 1;
    return ((_points - current.minPoints) / span).clamp(0.0, 1.0);
  }

  static String dateKey(DateTime day) {
    final String month = day.month.toString().padLeft(2, '0');
    final String date = day.day.toString().padLeft(2, '0');
    return '${day.year}-$month-$date';
  }

  static int _dayNumber(DateTime day) =>
      DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  /// The three quests for a given day.
  List<QuestDef> questsFor(DateTime day) {
    final int start = _dayNumber(day).abs() % rotatingPool.length;
    return <QuestDef>[
      checkInQuest,
      rotatingPool[start],
      rotatingPool[(start + 1) % rotatingPool.length],
    ];
  }

  List<QuestDef> get todayQuests => questsFor(DateTime.now());

  bool isDone(String questId, {DateTime? day}) {
    final String key = dateKey(day ?? DateTime.now());
    return _days[key]?.containsKey(questId) ?? false;
  }

  /// Kept quest ids for [day] if the widget needs a quick check.
  bool hasAnyOn(DateTime day) => completedOn(day) > 0;

  bool get allDoneToday =>
      todayQuests.every((QuestDef quest) => isDone(quest.id));

  /// How many of the three quests are done for [day].
  int completedOn(DateTime day) {
    final Map<String, int>? done = _days[dateKey(day)];
    if (done == null || done.isEmpty) return 0;
    return questsFor(
      day,
    ).where((QuestDef quest) => done.containsKey(quest.id)).length;
  }

  /// Number of the last [days] days (today included) with all quests done.
  int perfectDays({int days = 7}) {
    final DateTime now = DateTime.now();
    int total = 0;
    for (int i = 0; i < days; i++) {
      final DateTime day = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: i));
      if (completedOn(day) >= questsFor(day).length) total++;
    }
    return total;
  }

  /// Loads today's state and marks the daily check-in. Safe to call often.
  /// Call it again after the app resumes so a new day starts cleanly.
  Future<void> ensureStarted() {
    if (_started) {
      _syncToday();
      return Future<void>.value();
    }
    return _starting ??= _start();
  }

  /// Marks today's check-in when the date rolled over while the app was open.
  void _syncToday() {
    if (isDone(checkInQuest.id)) return;
    _applyComplete(checkInQuest.id);
  }

  Future<void> _start() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final dynamic decoded = jsonDecode(raw);
        if (decoded is Map) {
          _points = _toInt(decoded['points']);
          final dynamic days = decoded['days'];
          if (days is Map) {
            days.forEach((dynamic key, dynamic value) {
              if (value is! Map) return;
              final Map<String, int> day = <String, int>{};
              value.forEach((dynamic questId, dynamic ts) {
                day[questId.toString()] = _toInt(ts);
              });
              if (day.isNotEmpty) _days[key.toString()] = day;
            });
          }
        }
      }
    } catch (error) {
      debugPrint('SYSLOG: Quest cache read skipped: $error');
    }

    try {
      _uid = await PulseAnalyticsService().getDeviceId();
      final DataSnapshot snap = await _db.child('quests').child(_uid!).get();
      final dynamic raw = snap.value;
      if (raw is Map) {
        final int cloudPoints = _toInt(raw['points']);
        if (cloudPoints > _points) _points = cloudPoints;
        final dynamic days = raw['days'];
        if (days is Map) {
          days.forEach((dynamic key, dynamic value) {
            if (value is! Map) return;
            final String date = key.toString();
            final Map<String, int> day = _days.putIfAbsent(
              date,
              () => <String, int>{},
            );
            value.forEach((dynamic questId, dynamic ts) {
              day.putIfAbsent(questId.toString(), () => _toInt(ts));
            });
          });
        }
      }
    } catch (error) {
      debugPrint('SYSLOG: Quest cloud load skipped: $error');
    }

    _pruneOldDays();
    _started = true;
    notifyListeners();
    _applyComplete(checkInQuest.id);
    _schedulePersist();
  }

  void _pruneOldDays() {
    final DateTime cutoff = DateTime.now().subtract(
      const Duration(days: _keepDays),
    );
    final String cutoffKey = dateKey(cutoff);
    _days.removeWhere((String key, _) => key.compareTo(cutoffKey) < 0);
  }

  /// Marks a quest as done for today. Returns true only on the first time.
  Future<bool> complete(String questId) async {
    await ensureStarted();
    return _applyComplete(questId);
  }

  bool _applyComplete(String questId) {
    final DateTime now = DateTime.now();
    final String date = dateKey(now);
    final List<QuestDef> quests = questsFor(now);
    if (!quests.any((QuestDef q) => q.id == questId)) {
      return false;
    }
    final Map<String, int> day = _days.putIfAbsent(date, () => <String, int>{});
    if (day.containsKey(questId)) return false;

    _points += quests
        .firstWhere((QuestDef quest) => quest.id == questId)
        .points;
    day[questId] = now.millisecondsSinceEpoch;

    // The bonus is never granted on its own. It follows all three quests.
    if (quests.every((QuestDef quest) => day.containsKey(quest.id)) &&
        !day.containsKey('bonus')) {
      day['bonus'] = now.millisecondsSinceEpoch;
      _points += allDoneBonus;
    }

    notifyListeners();
    _schedulePersist();
    return true;
  }

  /// Called when the member does a real action in the app.
  Future<void> noteEvent(String event) async {
    try {
      await ensureStarted();
      final DateTime now = DateTime.now();
      for (final QuestDef quest in questsFor(now)) {
        if (quest.event == event) _applyComplete(quest.id);
      }
    } catch (error) {
      debugPrint('SYSLOG: Quest event skipped: $error');
    }
  }

  void _schedulePersist() {
    _writeQueue = _writeQueue.then((_) => _persist()).catchError((
      Object error,
    ) {
      debugPrint('SYSLOG: Quest persist skipped: $error');
    });
  }

  Future<void> _persist() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final Map<String, dynamic> days = <String, dynamic>{};
      _days.forEach((String key, Map<String, int> value) {
        days[key] = Map<String, dynamic>.from(value);
      });
      await prefs.setString(
        _prefsKey,
        jsonEncode(<String, dynamic>{'points': _points, 'days': days}),
      );
    } catch (error) {
      debugPrint('SYSLOG: Quest cache write skipped: $error');
    }

    try {
      final String uid = _uid ?? await PulseAnalyticsService().getDeviceId();
      _uid = uid;
      final Map<String, dynamic> days = <String, dynamic>{};
      _days.forEach((String key, Map<String, int> value) {
        days[key] = Map<String, dynamic>.from(value);
      });
      await _db.child('quests').child(uid).update(<String, dynamic>{
        'points': _points,
        'days': days,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (error) {
      debugPrint('SYSLOG: Quest cloud write skipped: $error');
    }
  }

  static int _toInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
