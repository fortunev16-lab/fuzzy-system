import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

  const ExploreRatingSummary.empty()
      : average = 0,
        count = 0,
        myRating = null;
}

class ExploreEngagementService {
  ExploreEngagementService._();

  static final ExploreEngagementService instance = ExploreEngagementService._();

  static const int maxCommentLength = 500;
  static const int minRating = 1;
  static const int maxRating = 5;

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  Future<String> currentUid() => PulseAnalyticsService().getDeviceId();

  Future<String> currentHandle(String uid) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? local = prefs.getString('pulse_handle')?.trim();
      if (local != null && local.isNotEmpty) return local;
    } catch (_) {}

    try {
      final DataSnapshot snap =
          await _database.ref('leaderboard').child(uid).child('handle').get();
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
          comments.add(ExploreComment(
            id: key.toString(),
            uid: uid?.toString() ?? '',
            handle: cleanHandle,
            text: text,
            createdAt: createdAt,
          ));
        });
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
    await _database
        .ref('explore_comments')
        .child(promoId)
        .push()
        .set(<String, Object>{
      'uid': uid,
      'handle': handle,
      'text': trimmed,
      'createdAt': ServerValue.timestamp,
    });
  }

  Stream<ExploreRatingSummary> ratingStream(String promoId) async* {
    final String uid = await currentUid();
    yield* _database
        .ref('explore_ratings')
        .child(promoId)
        .onValue
        .map((DatabaseEvent event) => _parseRatings(event.snapshot.value, uid));
  }

  Future<void> setRating(String promoId, int rating) async {
    if (rating < minRating || rating > maxRating) {
      throw RangeError.range(rating, minRating, maxRating, 'rating');
    }
    final String uid = await currentUid();
    await _database
        .ref('explore_ratings')
        .child(promoId)
        .child(uid)
        .set(<String, Object>{
      'rating': rating,
      'updatedAt': ServerValue.timestamp,
    });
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
}
