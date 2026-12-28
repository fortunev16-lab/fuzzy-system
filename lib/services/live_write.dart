import 'dart:async';

import 'package:firebase_database/firebase_database.dart';

/// Marks a write that timed out, so it stops before changing Firebase.
class LiveWriteGuard {
  bool _cancelled = false;

  void ensureActive() {
    if (_cancelled) {
      throw TimeoutException('The write was cancelled after it timed out.');
    }
  }
}

/// Runs one Firebase write for an optimistic action.
///
/// Fails fast when the device is offline. If a write times out, [revert] is
/// queued so the late write cannot change the saved value later.
Future<T> liveWrite<T>(
  Future<T> Function(LiveWriteGuard guard) write, {
  Future<void> Function()? revert,
  Duration timeout = const Duration(seconds: 8),
}) async {
  if (!await isFirebaseConnected()) {
    throw StateError('You are offline. Check your connection and try again.');
  }
  final LiveWriteGuard guard = LiveWriteGuard();
  final Future<T> operation = write(guard);
  try {
    return await operation.timeout(timeout);
  } on TimeoutException {
    guard._cancelled = true;
    if (revert != null) {
      unawaited(revert().then<void>((_) {}, onError: (Object _) {}));
    }
    // Consume any late result or error from the timed-out operation.
    unawaited(operation.then<void>((_) {}, onError: (Object _) {}));
    rethrow;
  }
}

Future<bool> isFirebaseConnected() async {
  try {
    final DatabaseEvent event = await FirebaseDatabase.instance
        .ref('.info/connected')
        .onValue
        .first
        .timeout(const Duration(seconds: 2));
    return event.snapshot.value == true;
  } catch (_) {
    return false;
  }
}
