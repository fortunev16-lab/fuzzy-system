import 'package:firebase_database/firebase_database.dart';

import 'explore_engagement_service.dart';
import 'live_write.dart';
import 'pulse_analytics_service.dart';

/// One post on the Collab board: a builder looking for a teammate.
class CollabPost {
  final String id;
  final String uid;
  final String handle;
  final String title;
  final String need;
  final String details;
  final String contact;
  final int createdAt;
  final bool open;
  final int interests;
  final bool iAmInterested;

  const CollabPost({
    required this.id,
    required this.uid,
    required this.handle,
    required this.title,
    required this.need,
    required this.details,
    required this.contact,
    required this.createdAt,
    required this.open,
    required this.interests,
    required this.iAmInterested,
  });
}

/// Collab board, stored at `collab_posts/{postId}`.
class CollabService {
  CollabService._();

  static final CollabService instance = CollabService._();

  static const List<String> roles = <String>[
    'Designer',
    'Developer',
    'Tester',
    'Marketer',
    'Co-builder',
    'Other',
  ];

  static const int maxTitle = 60;
  static const int maxDetails = 300;
  static const int maxContact = 100;

  final DatabaseReference _db = FirebaseDatabase.instance.ref();

  Future<String> currentUid() => PulseAnalyticsService().getDeviceId();

  Future<String> currentHandle() async {
    final String uid = await currentUid();
    return ExploreEngagementService.instance.currentHandle(uid);
  }

  Stream<List<CollabPost>> openPostsStream(String myUid) {
    return _db.child('collab_posts').limitToLast(100).onValue.map((
      DatabaseEvent event,
    ) {
      final List<CollabPost> posts = <CollabPost>[];
      final dynamic raw = event.snapshot.value;
      if (raw is Map) {
        raw.forEach((dynamic key, dynamic value) {
          if (value is! Map) return;
          final bool closed = value['open'] == false;
          // Closed posts stay visible to their author so they can reopen them.
          if (closed && value['uid']?.toString() != myUid) return;
          final String title = value['title']?.toString().trim() ?? '';
          if (title.isEmpty) return;
          final Map<dynamic, dynamic> interests = value['interests'] is Map
              ? value['interests'] as Map
              : const <dynamic, dynamic>{};
          posts.add(
            CollabPost(
              id: key.toString(),
              uid: value['uid']?.toString() ?? '',
              handle: (value['handle']?.toString().trim().isNotEmpty ?? false)
                  ? value['handle'].toString().trim()
                  : 'Squad Member',
              title: title,
              need: value['need']?.toString() ?? 'Other',
              details: value['details']?.toString() ?? '',
              contact: value['contact']?.toString() ?? '',
              createdAt: _toInt(value['createdAt']),
              open: value['open'] != false,
              interests: interests.length,
              iAmInterested: myUid.isNotEmpty && interests.containsKey(myUid),
            ),
          );
        });
      }
      posts.sort(
        (CollabPost a, CollabPost b) => b.createdAt.compareTo(a.createdAt),
      );
      return posts;
    });
  }

  Future<void> createPost({
    required String title,
    required String need,
    required String details,
    required String contact,
    int? createdAt,
  }) async {
    final String cleanTitle = title.trim();
    final String cleanDetails = details.trim();
    final String cleanContact = contact.trim();
    if (cleanTitle.length < 3 || cleanTitle.length > maxTitle) {
      throw ArgumentError('Keep the title between 3 and $maxTitle characters.');
    }
    if (!roles.contains(need)) {
      throw ArgumentError('Choose who you need.');
    }
    if (cleanDetails.length < 5 || cleanDetails.length > maxDetails) {
      throw ArgumentError(
        'Keep the details between 5 and $maxDetails characters.',
      );
    }
    if (cleanContact.length < 3 || cleanContact.length > maxContact) {
      throw ArgumentError(
        'Add a contact between 3 and $maxContact characters.',
      );
    }
    final DatabaseReference postRef = _db.child('collab_posts').push();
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
      guard.ensureActive();
      await postRef.set(<String, dynamic>{
        'uid': uid,
        'handle': handle,
        'title': cleanTitle,
        'need': need,
        'details': cleanDetails,
        'contact': cleanContact,
        'createdAt': createdAt ?? DateTime.now().millisecondsSinceEpoch,
        'open': true,
      });
    }, revert: () => postRef.remove());
  }

  Future<bool> toggleInterest(String postId) {
    DatabaseReference? writeRef;
    bool? writtenInterest;
    return liveWrite(
      (LiveWriteGuard guard) async {
        final String uid = await currentUid();
        if (uid.isEmpty) {
          throw StateError('Could not link this device. Try again.');
        }
        final DataSnapshot postSnap = await _db
            .child('collab_posts')
            .child(postId)
            .get();
        if (!postSnap.exists || postSnap.value is! Map) {
          throw StateError('This post no longer exists.');
        }
        final dynamic postRaw = postSnap.value;
        if (postRaw is Map && postRaw['open'] == false) {
          throw StateError('This post is closed.');
        }
        final DatabaseReference ref = _db
            .child('collab_posts')
            .child(postId)
            .child('interests')
            .child(uid);
        final DataSnapshot snap = await ref.get();
        final bool nowInterested = !(snap.exists && snap.value == true);
        guard.ensureActive();
        writeRef = ref;
        writtenInterest = nowInterested;
        if (nowInterested) {
          await ref.set(true);
        } else {
          await ref.remove();
        }
        return nowInterested;
      },
      revert: () async {
        final DatabaseReference? ref = writeRef;
        final bool? desired = writtenInterest;
        if (ref == null || desired == null) return;
        if (desired) {
          await ref.remove();
        } else {
          await ref.set(true);
        }
      },
    );
  }

  /// Writes the desired interest state directly. Safe to call from optimistic
  /// UI.
  Future<void> setInterest(String postId, bool interested) {
    DatabaseReference? writeRef;
    return liveWrite(
      (LiveWriteGuard guard) async {
        final String uid = await currentUid();
        if (uid.isEmpty) {
          throw StateError('Could not link this device. Try again.');
        }
        final DatabaseReference ref = _db
            .child('collab_posts')
            .child(postId)
            .child('interests')
            .child(uid);
        guard.ensureActive();
        writeRef = ref;
        if (interested) {
          await ref.set(true);
        } else {
          await ref.remove();
        }
      },
      revert: () async {
        final DatabaseReference? ref = writeRef;
        if (ref == null) return;
        if (interested) {
          await ref.remove();
        } else {
          await ref.set(true);
        }
      },
    );
  }

  Future<void> closePost(String postId) {
    final DatabaseReference postRef = _db.child('collab_posts').child(postId);
    bool loaded = false;
    bool previousOpen = true;
    Object? previousClosedAt;
    return liveWrite(
      (LiveWriteGuard guard) async {
        final String uid = await currentUid();
        final Map<dynamic, dynamic> raw = await _readAuthorPost(
          postId,
          uid,
          'Only the author can close this post.',
        );
        loaded = true;
        previousOpen = raw['open'] != false;
        previousClosedAt = raw['closedAt'];
        guard.ensureActive();
        await postRef.update(<String, dynamic>{
          'open': false,
          'closedAt': DateTime.now().millisecondsSinceEpoch,
        });
      },
      revert: () async {
        if (!loaded) return;
        await postRef.update(<String, dynamic>{
          'open': previousOpen,
          'closedAt': previousClosedAt,
        });
      },
    );
  }

  /// Author-only: put a closed post back on the open board.
  Future<void> reopenPost(String postId) {
    final DatabaseReference postRef = _db.child('collab_posts').child(postId);
    bool loaded = false;
    bool previousOpen = false;
    Object? previousClosedAt;
    return liveWrite(
      (LiveWriteGuard guard) async {
        final String uid = await currentUid();
        final Map<dynamic, dynamic> raw = await _readAuthorPost(
          postId,
          uid,
          'Only the author can reopen this post.',
        );
        loaded = true;
        previousOpen = raw['open'] != false;
        previousClosedAt = raw['closedAt'];
        guard.ensureActive();
        await postRef.update(<String, dynamic>{'open': true, 'closedAt': null});
      },
      revert: () async {
        if (!loaded) return;
        await postRef.update(<String, dynamic>{
          'open': previousOpen,
          'closedAt': previousClosedAt,
        });
      },
    );
  }

  Future<Map<dynamic, dynamic>> _readAuthorPost(
    String postId,
    String uid,
    String message,
  ) async {
    final DataSnapshot snap = await _db
        .child('collab_posts')
        .child(postId)
        .get();
    if (!snap.exists || snap.value is! Map) {
      throw StateError('This post no longer exists.');
    }
    final Map<dynamic, dynamic> raw = snap.value as Map<dynamic, dynamic>;
    if (raw['uid']?.toString() != uid) {
      throw StateError(message);
    }
    return raw;
  }

  static int _toInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
