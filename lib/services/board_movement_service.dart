import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the Squad board ranks for the current week and the week before.
///
/// Each entry key (squad id or member uid) keeps its latest rank for the open
/// week. When a new week starts, the old ranks become last week's ranks, so
/// the board can show a small up/down hint for each place.
class BoardMovementService {
  BoardMovementService._();

  static final BoardMovementService instance = BoardMovementService._();

  static const String _prefsKey = 'squad_board_ranks_v1';

  String _week = '';
  Map<String, int> _ranks = <String, int>{};
  String _prevWeek = '';
  Map<String, int> _prevRanks = <String, int>{};
  bool _loaded = false;
  DateTime? _lastSave;

  bool get isLoaded => _loaded;

  /// Monday of the week that holds [day], as a stable text key.
  static String weekKey(DateTime day) {
    final DateTime date = DateTime(day.year, day.month, day.day);
    final DateTime monday = date.subtract(Duration(days: date.weekday - 1));
    return '${monday.year}-${monday.month.toString().padLeft(2, '0')}-'
        '${monday.day.toString().padLeft(2, '0')}';
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final dynamic decoded = json.decode(raw);
        if (decoded is Map) {
          _week = decoded['week']?.toString() ?? '';
          _ranks = _parseRanks(decoded['ranks']);
          _prevWeek = decoded['prevWeek']?.toString() ?? '';
          _prevRanks = _parseRanks(decoded['prevRanks']);
        }
      }
    } catch (_) {}

    final DateTime now = DateTime.now();
    final String current = weekKey(now);
    if (_week != current) {
      final String lastWeek = weekKey(now.subtract(const Duration(days: 7)));
      if (_week == lastWeek) {
        _prevWeek = _week;
        _prevRanks = Map<String, int>.from(_ranks);
      } else {
        _prevWeek = '';
        _prevRanks = <String, int>{};
      }
      _week = current;
      _ranks = <String, int>{};
      _lastSave = null;
      await _save();
    }
  }

  /// Stores the fresh ranks for the open week. Saves to disk at most once
  /// every 30 seconds, because live presence changes the order often.
  void record(Map<String, int> ranks) {
    if (!_loaded) return;
    final DateTime now = DateTime.now();
    final String current = weekKey(now);
    if (_week != current) {
      final String lastWeek = weekKey(now.subtract(const Duration(days: 7)));
      if (_week == lastWeek) {
        _prevWeek = _week;
        _prevRanks = Map<String, int>.from(_ranks);
      } else {
        _prevWeek = '';
        _prevRanks = <String, int>{};
      }
      _week = current;
      _ranks = <String, int>{};
      _lastSave = null;
    }
    _ranks = Map<String, int>.from(ranks);
    if (_lastSave != null &&
        now.difference(_lastSave!) < const Duration(seconds: 30)) {
      return;
    }
    _lastSave = now;
    _save();
  }

  /// Places moved since last week. Positive means up, negative means down,
  /// and null means there is no last week place to compare with.
  int? deltaFor(String entryKey, int rank) {
    final int? before = _prevRanks[entryKey];
    if (before == null) return null;
    return before - rank;
  }

  Map<String, int> _parseRanks(dynamic raw) {
    final Map<String, int> out = <String, int>{};
    if (raw is Map) {
      raw.forEach((dynamic key, dynamic value) {
        final int? rank = value is num
            ? value.toInt()
            : int.tryParse(value?.toString() ?? '');
        if (rank != null && rank > 0) out[key.toString()] = rank;
      });
    }
    return out;
  }

  Future<void> _save() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        json.encode(<String, dynamic>{
          'week': _week,
          'ranks': _ranks,
          'prevWeek': _prevWeek,
          'prevRanks': _prevRanks,
        }),
      );
    } catch (_) {}
  }
}
