import 'dart:async';
import 'dart:convert';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'live_write.dart';
import 'pulse_analytics_service.dart';

/// One comment on an Explore spotlight. Stored at
/// `explore_comments/{promoId}/{commentId}`.
class ExploreComment {
  final String id;
  final String uid;
  final String handle;
  final String text;
  final int createdAt;

  const ExploreComment({
    required this.id,
    required this.uid,
    required this.handle,
    required this.text,
    required this.createdAt,
  });
}

/// Rating summary for one Explore spotlight. The average and count are
/// computed from the individual per-user entries in
/// `explore_ratings/{promoId}/{uid}` so no stored aggregate can be forged.
class ExploreRatingSummary {
  final double average;
  final int count;
  final int? myRating;

  const ExploreRatingSummary({
    required this.average,
    required this.count,
    this.myRating,
  });

  const ExploreRatingSummary.empty() : average = 0, count = 0, myRating = null;
}

class ExploreEngagementService {
  ExploreEngagementService._();

  static final ExploreEngagementService instance = ExploreEngagementService._();

  static const int maxCommentLength = 500;
  static const int minRating = 1;
  static const int maxRating = 5;

  static const String _ratingsMapCacheKey = 'explore_ratings_map_v1';

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  final Map<String, ValueNotifier<List<ExploreComment>>> _optimisticComments =
      <String, ValueNotifier<List<ExploreComment>>>{};

  /// Comments that were sent but are still on their way to Firebase.
  ValueNotifier<List<ExploreComment>> optimisticComments(String promoId) {
    return _optimisticComments.putIfAbsent(
      promoId,
      () => ValueNotifier<List<ExploreComment>>(const <ExploreComment>[]),
    );
  }

  void _removeOptimisticComment(String promoId, String id) {
    final ValueNotifier<List<ExploreComment>>? optimistic =
        _optimisticComments[promoId];
    if (optimistic == null) return;
    optimistic.value = optimistic.value
        .where((ExploreComment c) => c.id != id)
        .toList();
  }

  Future<String> currentUid() => PulseAnalyticsService().getDeviceId();

  // ---------------------------------------------------------------------------
  // Offline cache helpers. Featured content, rating summaries and comment
  // counts are cached locally. Images and comment bodies are not cached.
  // ---------------------------------------------------------------------------

  String _summaryCacheKey(String promoId) =>
      'explore_rating_summary_v1_$promoId';
  String _commentCountCacheKey(String promoId) =>
      'explore_comment_count_v1_$promoId';

  Future<ExploreRatingSummary?> _readCachedSummary(String promoId) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_summaryCacheKey(promoId));
      if (raw == null || raw.isEmpty) return null;
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final num average = decoded['average'] is num
          ? decoded['average'] as num
          : 0;
      final num count = decoded['count'] is num ? decoded['count'] as num : 0;
      final dynamic my = decoded['myRating'];
      final int? myRating = my is num ? my.toInt() : null;
      if (count.toInt() <= 0 && myRating == null) return null;
      return ExploreRatingSummary(
        average: average.toDouble(),
        count: count.toInt(),
        myRating: myRating,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCachedSummary(
    String promoId,
    ExploreRatingSummary summary,
  ) async {
    try {
      // Keep the last useful summary if an empty/offline event arrives.
      if (summary.count <= 0 && summary.myRating == null) return;
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _summaryCacheKey(promoId),
        jsonEncode(<String, dynamic>{
          'average': summary.average,
          'count': summary.count,
          'myRating': summary.myRating,
        }),
      );
    } catch (_) {}
  }

  Future<int?> cachedCommentCount(String promoId) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_commentCountCacheKey(promoId));
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCommentCount(String promoId, int count) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_commentCountCacheKey(promoId), count);
    } catch (_) {}
  }

  Future<Map<String, double>> cachedRatingsMap() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_ratingsMapCacheKey);
      if (raw == null || raw.isEmpty) return <String, double>{};
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, double>{};
      final Map<String, double> ratings = <String, double>{};
      decoded.forEach((dynamic key, dynamic value) {
        if (value is num && value > 0) {
          ratings[key.toString()] = value.toDouble();
        }
      });
      return ratings;
    } catch (_) {
      return <String, double>{};
    }
  }

  Future<void> _writeCachedRatingsMap(Map<String, double> ratings) async {
    try {
      if (ratings.isEmpty) return;
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_ratingsMapCacheKey, jsonEncode(ratings));
    } catch (_) {}
  }

  Future<String> currentHandle(String uid) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? local = prefs.getString('pulse_handle')?.trim();
      if (local != null && local.isNotEmpty) return local;
    } catch (_) {}

    try {
      final DataSnapshot snap = await _database
          .ref('leaderboard')
          .child(uid)
          .child('handle')
          .get();
      final String? remote = snap.value?.toString().trim();
      if (remote != null && remote.isNotEmpty) return remote;
    } catch (_) {}

    return 'Squad Member';
  }

  Stream<List<ExploreComment>> commentsStream(String promoId) {
    return _database
        .ref('explore_comments')
        .child(promoId)
        .orderByChild('createdAt')
        .onValue
        .map((DatabaseEvent event) {
          final List<ExploreComment> comments = <ExploreComment>[];
          final dynamic raw = event.snapshot.value;
          if (raw is Map) {
            raw.forEach((dynamic key, dynamic value) {
              if (value is! Map) return;
              final dynamic text = value['text'];
              final dynamic handle = value['handle'];
              final dynamic uid = value['uid'];
              if (text is! String || text.trim().isEmpty) return;
              final String cleanHandle =
                  handle is String && handle.trim().isNotEmpty
                  ? handle.trim()
                  : 'Squad Member';
              final dynamic created = value['createdAt'];
              final int createdAt = created is num
                  ? created.toInt()
                  : int.tryParse(created?.toString() ?? '') ?? 0;
              comments.add(
                ExploreComment(
                  id: key.toString(),
                  uid: uid?.toString() ?? '',
                  handle: cleanHandle,
                  text: text,
                  createdAt: createdAt,
                ),
              );
            });
            // Cache the live count (not the comment bodies) for offline display.
            unawaited(_writeCommentCount(promoId, comments.length));
          }
          comments.sort(
            (ExploreComment a, ExploreComment b) =>
                b.createdAt.compareTo(a.createdAt),
          );
          return comments;
        });
  }

  Future<void> addComment(String promoId, String text) async {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(text, 'text', 'Comment cannot be empty.');
    }
    if (trimmed.length > maxCommentLength) {
      throw ArgumentError.value(text, 'text', 'Comment is too long.');
    }
    final String uid = await currentUid();
    final String handle = await currentHandle(uid);
    final DatabaseReference ref = _database
        .ref('explore_comments')
        .child(promoId)
        .push();
    final String id =
        ref.key ?? 'pending-${DateTime.now().microsecondsSinceEpoch}';
    final ExploreComment pending = ExploreComment(
      id: id,
      uid: uid,
      handle: handle,
      text: trimmed,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    final ValueNotifier<List<ExploreComment>> optimistic = optimisticComments(
      promoId,
    );
    optimistic.value = <ExploreComment>[
      pending,
      ...optimistic.value.where((ExploreComment c) => c.id != id),
    ];
    try {
      await liveWrite((LiveWriteGuard guard) async {
        guard.ensureActive();
        await ref.set(<String, Object>{
          'uid': uid,
          'handle': handle,
          'text': trimmed,
          'createdAt': ServerValue.timestamp,
        });
      }, revert: () => ref.remove());
    } catch (_) {
      _removeOptimisticComment(promoId, id);
      rethrow;
    }
    // The live stream takes over; drop the local copy shortly after.
    Future<void>.delayed(
      const Duration(seconds: 6),
      () => _removeOptimisticComment(promoId, id),
    );
  }

  Stream<ExploreRatingSummary> ratingStream(String promoId) async* {
    final ExploreRatingSummary? cached = await _readCachedSummary(promoId);
    if (cached != null) yield cached;
    final String uid = await currentUid();
    yield* _database.ref('explore_ratings').child(promoId).onValue.map((
      DatabaseEvent event,
    ) {
      final ExploreRatingSummary summary = _parseRatings(
        event.snapshot.value,
        uid,
      );
      unawaited(_writeCachedSummary(promoId, summary));
      return summary;
    });
  }

  Future<void> setRating(
    String promoId,
    int rating, {
    int? previousRating,
  }) async {
    if (rating < minRating || rating > maxRating) {
      throw RangeError.range(rating, minRating, maxRating, 'rating');
    }
    final String uid = await currentUid();
    final DatabaseReference ratingRef = _database
        .ref('explore_ratings')
        .child(promoId)
        .child(uid);
    await liveWrite(
      (LiveWriteGuard guard) async {
        guard.ensureActive();
        await ratingRef.set(<String, Object>{
          'rating': rating,
          'updatedAt': ServerValue.timestamp,
        });
      },
      revert: () async {
        if (previousRating == null) {
          await ratingRef.remove();
        } else {
          await ratingRef.set(<String, Object>{
            'rating': previousRating,
            'updatedAt': ServerValue.timestamp,
          });
        }
      },
    );
  }

  ExploreRatingSummary _parseRatings(dynamic raw, String uid) {
    if (raw is! Map) return const ExploreRatingSummary.empty();
    double sum = 0;
    int count = 0;
    int? myRating;
    raw.forEach((dynamic key, dynamic value) {
      if (value is! Map) return;
      final dynamic rawRating = value['rating'];
      final num? parsed = rawRating is num
          ? rawRating
          : num.tryParse(rawRating?.toString() ?? '');
      if (parsed == null || parsed < minRating || parsed > maxRating) return;
      final double rating = parsed.toDouble();
      sum += rating;
      count++;
      if (key.toString() == uid) {
        final int rounded = rating.round();
        if (rounded >= minRating && rounded <= maxRating) {
          myRating = rounded;
        }
      }
    });
    return ExploreRatingSummary(
      average: count == 0 ? 0 : sum / count,
      count: count,
      myRating: myRating,
    );
  }

  /// Stream of average ratings for all promos: Map<promoId, averageRating>.
  /// Emits the cached map first so Trending Now stays ranked offline.
  Stream<Map<String, double>> allRatingsStream() async* {
    final Map<String, double> cached = await cachedRatingsMap();
    if (cached.isNotEmpty) yield cached;
    yield* _database.ref('explore_ratings').onValue.map((DatabaseEvent event) {
      final Map<String, double> ratings = <String, double>{};
      final dynamic raw = event.snapshot.value;
      if (raw is Map) {
        raw.forEach((dynamic promoId, dynamic val) {
          if (val is! Map) return;
          double sum = 0;
          int count = 0;
          val.forEach((dynamic uid, dynamic ratingVal) {
            if (ratingVal is! Map) return;
            final dynamic rawRating = ratingVal['rating'];
            final num? parsed = rawRating is num
                ? rawRating
                : num.tryParse(rawRating?.toString() ?? '');
            if (parsed != null && parsed >= minRating && parsed <= maxRating) {
              sum += parsed.toDouble();
              count++;
            }
          });
          if (count > 0) {
            ratings[promoId.toString()] = sum / count;
          }
        });
        if (ratings.isNotEmpty) {
          unawaited(_writeCachedRatingsMap(ratings));
        }
      }
      return ratings;
    });
  }
}
