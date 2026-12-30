import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Short haptic helpers for feedback that is not a normal press.
///
/// The engine pulse uses a short native vibration when the Android channel is
/// present. Other platforms, or a channel failure, fall back to the system
/// haptic feedback.
class AppHaptics {
  const AppHaptics._();

  static const MethodChannel _channel = MethodChannel(
    'com.mysquad.elite.network/pulse',
  );

  /// A light warning pulse for failed saves and rollbacks.
  static void warning() {
    HapticFeedback.mediumImpact();
  }

  /// A soft pulse for small confirmations.
  static void success() {
    HapticFeedback.selectionClick();
  }

  /// A strong beat for the revving engine. [intensity] runs from 0 to 1.
  static Future<void> enginePulse(double intensity) async {
    final double k = intensity.clamp(0.0, 1.0);
    final int duration = (14 + 28 * k).round();
    final int amplitude = (96 + 156 * k).round().clamp(1, 255);
    final bool done = await _nativeVibrate(duration, amplitude);
    if (done) return;
    if (k >= 0.7) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
  }

  /// A short tick for drag start and small steps.
  static Future<void> tick() async {
    final bool done = await _nativeVibrate(10, 90);
    if (!done) HapticFeedback.selectionClick();
  }

  /// The final kick when the slider commits a join or leave.
  static Future<void> commit() async {
    final bool done = await _nativeVibrate(48, 255);
    if (!done) HapticFeedback.heavyImpact();
  }

  static Future<bool> _nativeVibrate(int duration, int amplitude) async {
    // Only Android uses the native vibrator. Other platforms use system
    // haptics at once, without a failed channel call.
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final bool? ok = await _channel.invokeMethod<bool>(
        'haptic',
        <String, dynamic>{'duration': duration, 'amplitude': amplitude},
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }
}
