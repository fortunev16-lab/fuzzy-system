import 'dart:async';

import 'package:firebase_database/firebase_database.dart';

import 'explore_engagement_service.dart';
import 'live_write.dart';
import 'pulse_analytics_service.dart';
import 'quest_service.dart';

/// A creator reply under one piece of feedback.
class FeedbackReply {
  final String text;
  final String byHandle;
  final String byUid;
  final int createdAt;

  const FeedbackReply({
    required this.text,
    required this.byHandle,
    required this.byUid,
    required this.createdAt,
  });

  factory FeedbackReply.fromMap(Map<dynamic, dynamic> map) {
    return FeedbackReply(
      text: map['text']?.toString() ?? '',
      byHandle: map['byHandle']?.toString() ?? 'Builder',
      byUid: map['byUid']?.toString() ?? '',
      createdAt: _toInt(map['createdAt']),
    );
  }

  static int _toInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

/// One structured note from a member to a builder: love, bug or idea.
class BuilderFeedback {
  final String id;
  final String promoId;
  final String uid;
  final String handle;
  final String type;
  final String text;
  final int createdAt;
  final int votes;
  final bool myVote;
  final FeedbackReply? reply;

  const BuilderFeedback({
    required this.id,
    required this.promoId,
    required this.uid,
    required this.handle,
    required this.type,
    required this.text,
    required this.createdAt,
    required this.votes,
    required this.myVote,
    this.reply,
  });
}

/// Builder feedback board, stored at `builder_feedback/{promoId}/{itemId}`.
class FeedbackService {
  FeedbackService._();

  static final FeedbackService instance = FeedbackService._();

  static const List<String> types = <String>['love', 'bug', 'idea'];

  /// Human label for a feedback type.
  static String labelFor(String type) {
    switch (type) {
      case 'love':
        return 'Love it';
      case 'bug':
        return 'Bug';
      default:
        return 'Idea';
    }
  }

  static const int maxText = 240;

  /// Promo fields that can hold the device id of the project owner.
  static const List<String> ownerKeys = <String>[
    'ownerUid',
    'uid',
    'buyerUid',
    'creatorUid',
    'createdBy',
    'deviceId',
  ];

  final DatabaseReference _db = FirebaseDatabase.instance.ref();

  Future<String> currentUid() => PulseAnalyticsService().getDeviceId();

  /// Device id of the project owner, when the promo record has one.
  Future<String> ownerUidOf(String promoId) async {
    try {
      final DataSnapshot snap = await _db
          .child('promotions')
          .child(promoId)
          .get();
      final dynamic raw = snap.value;
      if (raw is! Map) return '';
      for (final String key in ownerKeys) {
        final String value = raw[key]?.toString().trim() ?? '';
        if (value.isNotEmpty) return value;
      }
    } catch (_) {}
    return '';
  }

  Stream<List<BuilderFeedback>> feedbackStream(String promoId, String myUid) {
    return _db.child('builder_feedback').child(promoId).onValue.map((
      DatabaseEvent event,
    ) {
      final List<BuilderFeedback> items = <BuilderFeedback>[];
      final dynamic raw = event.snapshot.value;
      if (raw is Map) {
        raw.forEach((dynamic key, dynamic value) {
          if (value is! Map) return;
          final String text = value['text']?.toString().trim() ?? '';
          if (text.isEmpty) return;
          final String type = (value['type']?.toString() ?? 'idea')
              .toLowerCase();
          final Map<dynamic, dynamic> votes = value['votes'] is Map
              ? value['votes'] as Map
              : const <dynamic, dynamic>{};
          final FeedbackReply? reply = value['reply'] is Map
              ? FeedbackReply.fromMap(value['reply'] as Map)
              : null;
          items.add(
            BuilderFeedback(
              id: key.toString(),
              promoId: promoId,
              uid: value['uid']?.toString() ?? '',
              handle: (value['handle']?.toString().trim().isNotEmpty ?? false)
                  ? value['handle'].toString().trim()
                  : 'Squad Member',
              type: types.contains(type) ? type : 'idea',
              text: text,
              createdAt: _toInt(value['createdAt']),
              votes: votes.length,
              myVote: myUid.isNotEmpty && votes.containsKey(myUid),
              reply: reply,
            ),
          );
        });
      }
      items.sort((BuilderFeedback a, BuilderFeedback b) {
        final int byVotes = b.votes.compareTo(a.votes);
        if (byVotes != 0) return byVotes;
        return b.createdAt.compareTo(a.createdAt);
      });
      return items;
    });
  }

  /// Number of visible notes for one project. Used on the Explore tile.
  Stream<int> countStream(String promoId) {
    return _db.child('builder_feedback').child(promoId).onValue.map((
      DatabaseEvent event,
    ) {
      final dynamic raw = event.snapshot.value;
      if (raw is! Map) return 0;
      int count = 0;
      raw.forEach((dynamic key, dynamic value) {
        if (value is! Map) return;
        if ((value['text']?.toString().trim().isNotEmpty) ?? false) count++;
      });
      return count;
    });
  }

  Future<void> deleteFeedback({
    required String promoId,
    required String feedbackId,
  }) {
    final DatabaseReference itemRef = _db
        .child('builder_feedback')
        .child(promoId)
        .child(feedbackId);
    Map<String, dynamic>? previous;
    return liveWrite(
      (LiveWriteGuard guard) async {
        final String uid = await currentUid();
        final DataSnapshot snap = await itemRef.get();
        if (!snap.exists || snap.value is! Map) return;
        final dynamic raw = snap.value;
        if (raw is Map && raw['uid']?.toString() != uid) {
          throw StateError('You can only delete your own note.');
        }
        if (raw is Map) previous = Map<String, dynamic>.from(raw);
        guard.ensureActive();
        await itemRef.remove();
      },
      revert: () async {
        final Map<String, dynamic>? restore = previous;
        if (restore != null) await itemRef.set(restore);
      },
    );
  }

  Future<void> submit({
    required String promoId,
    required String promoTitle,
    required String type,
    required String text,
  }) async {
    if (promoId.trim().isEmpty) {
      throw ArgumentError('This project is not ready for feedback yet.');
    }
    if (!types.contains(type)) {
      throw ArgumentError('Choose love, bug or idea.');
    }
    final String clean = text.trim();
    if (clean.length < 2 || clean.length > maxText) {
      throw ArgumentError('Keep your note between 2 and $maxText characters.');
    }
    final DatabaseReference noteRef = _db
        .child('builder_feedback')
        .child(promoId.trim())
        .push();
    await liveWrite((LiveWriteGuard guard) async {
      final String uid = (await currentUid()).trim();
      if (uid.isEmpty) {
        throw StateError('Could not link this device. Try again.');
      }
      final String rawHandle = await ExploreEngagementService.instance
          .currentHandle(uid);
      final String handle = rawHandle.length > 64
          ? rawHandle.substring(0, 64)
          : (rawHandle.trim().isEmpty ? 'Squad Member' : rawHandle.trim());
      final String cleanTitle = promoTitle.trim().isEmpty
          ? 'Explore spotlight'
          : promoTitle.trim();
      guard.ensureActive();
      await noteRef.set(<String, dynamic>{
        'uid': uid,
        'handle': handle,
        'promoTitle': cleanTitle.length > 120
            ? cleanTitle.substring(0, 120)
            : cleanTitle,
        'type': type,
        'text': clean,
        'createdAt': DateTime.now().millisecondsSinceEpoch,
      });
      unawaited(QuestService.instance.noteEvent('feedback'));
    }, revert: () => noteRef.remove());
  }

  Future<bool> toggleVote({
    required String promoId,
    required String feedbackId,
  }) {
    DatabaseReference? writeRef;
    bool? writtenVote;
    return liveWrite(
      (LiveWriteGuard guard) async {
        final String uid = await currentUid();
        final DatabaseReference voteRef = _db
            .child('builder_feedback')
            .child(promoId)
            .child(feedbackId)
            .child('votes')
            .child(uid);
        final DataSnapshot snap = await voteRef.get();
        final bool nowVoted = !(snap.exists && snap.value == true);
        guard.ensureActive();
        writeRef = voteRef;
        writtenVote = nowVoted;
        if (nowVoted) {
          await voteRef.set(true);
        } else {
          await voteRef.remove();
        }
        return nowVoted;
      },
      revert: () async {
        final DatabaseReference? ref = writeRef;
        final bool? desired = writtenVote;
        if (ref == null || desired == null) return;
        if (desired) {
          await ref.remove();
        } else {
          await ref.set(true);
        }
      },
    );
  }

  /// Writes the desired vote state directly. Safe to call from optimistic UI.
  Future<void> setVote({
    required String promoId,
    required String feedbackId,
    required bool voted,
  }) async {
    final String uid = await currentUid();
    final DatabaseReference voteRef = _db
        .child('builder_feedback')
        .child(promoId)
        .child(feedbackId)
        .child('votes')
        .child(uid);
    await liveWrite(
      (LiveWriteGuard guard) async {
        guard.ensureActive();
        if (voted) {
          await voteRef.set(true);
        } else {
          await voteRef.remove();
        }
      },
      revert: () async {
        if (voted) {
          await voteRef.remove();
        } else {
          await voteRef.set(true);
        }
      },
    );
  }

  Future<void> reply({
    required String promoId,
    required String feedbackId,
    required String text,
  }) async {
    final String clean = text.trim();
    if (clean.length < 2 || clean.length > maxText) {
      throw ArgumentError('Keep your reply between 2 and $maxText characters.');
    }
    final DatabaseReference feedbackRef = _db
        .child('builder_feedback')
        .child(promoId)
        .child(feedbackId);
    bool loaded = false;
    Object? previousReply;
    await liveWrite(
      (LiveWriteGuard guard) async {
        final String uid = (await currentUid()).trim();
        if (uid.isEmpty) {
          throw StateError('Could not link this device. Try again.');
        }
        // Only the project owner can reply. Promos without an owner field stay
        // open so older records keep working.
        final String owner = await ownerUidOf(promoId);
        if (owner.isNotEmpty && owner != uid) {
          throw StateError('Only the project owner can reply.');
        }
        final String rawHandle = await ExploreEngagementService.instance
            .currentHandle(uid);
        final String handle = rawHandle.length > 64
            ? rawHandle.substring(0, 64)
            : (rawHandle.trim().isEmpty ? 'Squad Member' : rawHandle.trim());
        final DataSnapshot current = await feedbackRef.get();
        loaded = true;
        final dynamic currentValue = current.value;
        previousReply = currentValue is Map ? currentValue['reply'] : null;
        guard.ensureActive();
        await feedbackRef.update(<String, dynamic>{
          'reply': <String, dynamic>{
            'text': clean,
            'byUid': uid,
            'byHandle': handle,
            'createdAt': DateTime.now().millisecondsSinceEpoch,
          },
        });
      },
      revert: () async {
        if (!loaded) return;
        final dynamic prev = previousReply;
        await feedbackRef.update(<String, dynamic>{
          'reply': prev is Map ? Map<String, dynamic>.from(prev) : null,
        });
      },
    );
  }

  static int _toInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
