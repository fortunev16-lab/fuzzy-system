import 'package:firebase_database/firebase_database.dart';

/// Lightweight counters for Explore listings: views, link clicks and saves.
///
/// Each counter is a single number at `promotion_stats/{promoId}/{field}`.
/// Failures are ignored because stats must never block the Explore screen.
class PromotionStatsService {
  PromotionStatsService._();

  static final PromotionStatsService instance = PromotionStatsService._();

  final Set<String> _viewedThisSession = <String>{};

  String _safeKey(String promoId) {
    return promoId.trim().replaceAll(RegExp(r'[.#$\[\]/]'), '_');
  }

  Future<void> _bump(String promoId, String field, [int delta = 1]) async {
    final String key = _safeKey(promoId);
    if (key.isEmpty || delta == 0) return;
    try {
      await FirebaseDatabase.instance
          .ref('promotion_stats')
          .child(key)
          .child(field)
          .runTransaction((Object? value) {
            final int current = value is num ? value.toInt() : 0;
            final int next = current + delta;
            return Transaction.success(next < 0 ? 0 : next);
          });
    } catch (_) {}
  }

  /// Counts one detail view per listing per app session.
  Future<void> recordView(String promoId) async {
    final String key = _safeKey(promoId);
    if (key.isEmpty || !_viewedThisSession.add(key)) return;
    await _bump(promoId, 'views');
  }

  /// Counts one tap on the listing's "Open link" button.
  Future<void> recordClick(String promoId) => _bump(promoId, 'clicks');

  /// Adds one save, or removes one when the member unsaves the listing.
  Future<void> recordSave(String promoId, bool saved) {
    return _bump(promoId, 'saves', saved ? 1 : -1);
  }
}
