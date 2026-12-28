import 'package:flutter/services.dart';

/// Short haptic helpers for feedback that is not a normal press.
class AppHaptics {
  const AppHaptics._();

  /// A light warning pulse for failed saves and rollbacks.
  static void warning() {
    HapticFeedback.mediumImpact();
  }

  /// A soft pulse for small confirmations.
  static void success() {
    HapticFeedback.selectionClick();
  }
}
