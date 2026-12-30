import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Local, on-device memory of what the user looks at on Explore.
///
/// Scores are kept per category cluster and never leave the phone. Opening a
/// listing adds 1 point; choosing a category adds 0.5; rating a listing adds
/// 2 points. Clusters with a higher score move up on the Explore page.
class ExploreInterestService {
  ExploreInterestService._();

  static final ExploreInterestService instance = ExploreInterestService._();

  static const String _prefsKey = 'explore_interest_v1';
  static const double _maxScore = 30;
  static const double categoryBoost = 0.5;
  static const double openBoost = 1.0;
  static const double ratingBoost = 2.0;

  final Map<String, double> _scores = <String, double>{};
  bool _loaded = false;

  /// Canonical cluster key for raw category text from Firebase.
  /// Groups synonyms such as game, games and gaming into one cluster.
  static String groupKey(String category) {
    final String c = category.trim().toLowerCase();
    if (c.isEmpty) return 'other';
    if (c == 'game' || c == 'games' || c == 'gaming') return 'games';
    if (c == 'app' || c == 'apps') return 'apps';
    if (c == 'project' || c == 'projects' || c == 'shop' || c == 'shops') {
      return 'projects';
    }
    return c;
  }

  /// Header text shown above a cluster.
  static String groupLabel(String key) {
    switch (key) {
      case 'music':
        return 'Music';
      case 'games':
        return 'Gaming';
      case 'apps':
        return 'Apps';
      case 'projects':
        return 'Projects';
      case 'other':
        return 'More';
      default:
        return key.isEmpty ? 'More' : key[0].toUpperCase() + key.substring(1);
    }
  }

  Future<void> load() async {
    if (_loaded) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final dynamic decoded = json.decode(raw);
        if (decoded is Map) {
          decoded.forEach((dynamic key, dynamic value) {
            final num? parsed =
                value is num ? value : num.tryParse(value?.toString() ?? '');
            if (parsed != null && parsed > 0) {
              _scores[key.toString()] = parsed.toDouble();
            }
          });
        }
      }
    } catch (_) {}
    _loaded = true;
  }

  double scoreFor(String groupKey) => _scores[groupKey] ?? 0;

  Future<void> boost(String category, {double amount = 1}) async {
    final String key = groupKey(category);
    _scores[key] =
        ((_scores[key] ?? 0) + amount).clamp(0.0, _maxScore).toDouble();
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, json.encode(_scores));
    } catch (_) {}
  }
}
