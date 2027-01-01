import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/explore_promo.dart';
import 'promotion_stats_service.dart';

/// Saved Explore listings, kept on this device only.
///
/// The full listing snapshot is stored, so a saved listing still opens from
/// the Saved list even when it is no longer in the live promotions feed.
class ExploreBookmarksService extends ChangeNotifier {
  ExploreBookmarksService._();

  static final ExploreBookmarksService instance = ExploreBookmarksService._();

  static const String _prefsKey = 'explore_saved_v1';

  final Map<String, Map<String, dynamic>> _saved =
      <String, Map<String, dynamic>>{};
  bool _loaded = false;
  Future<void>? _loading;

  bool get isLoaded => _loaded;
  int get count => _saved.length;

  /// Saved listings as raw maps, newest saved first.
  List<Map<String, dynamic>> get savedMaps => _saved.values
      .toList()
      .reversed
      .map((Map<String, dynamic> m) => Map<String, dynamic>.from(m))
      .toList();

  bool isSaved(String promoId) => _saved.containsKey(promoId);

  Future<void> load() {
    if (_loaded) return Future<void>.value();
    return _loading ??= _load();
  }

  Future<void> _load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final dynamic decoded = json.decode(raw);
        if (decoded is List) {
          for (final dynamic item in decoded) {
            if (item is! Map) continue;
            final Map<String, dynamic> map = Map<String, dynamic>.from(item);
            final String id = map['id']?.toString().trim() ?? '';
            if (id.isNotEmpty) _saved[id] = map;
          }
        }
      }
    } catch (_) {}
    _loaded = true;
    notifyListeners();
  }

  /// Adds or removes [promo]. Returns true when it is now saved.
  Future<bool> toggle(ExplorePromo promo) async {
    await load();
    final String id = promo.id.trim();
    if (id.isEmpty) return false;
    final bool nowSaved;
    if (_saved.containsKey(id)) {
      _saved.remove(id);
      nowSaved = false;
    } else {
      _saved[id] = <String, dynamic>{
        'id': id,
        'title': promo.title,
        'desc': promo.description,
        'image': promo.imageUrl,
        'link': promo.link,
        'category': promo.category,
        'ownerUid': promo.ownerUid,
      };
      nowSaved = true;
    }
    notifyListeners();
    await _save();
    if (!promo.isPromote) {
      unawaited(PromotionStatsService.instance.recordSave(id, nowSaved));
    }
    return nowSaved;
  }

  Future<void> _save() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, json.encode(_saved.values.toList()));
    } catch (_) {}
  }
}
