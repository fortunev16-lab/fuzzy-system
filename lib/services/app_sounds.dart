import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Short sound cues for key moments. Each cue has a fixed volume so the mix
/// stays calm and never fights the member's own music.
enum AppSound {
  join('sounds/join.wav', 0.70),
  leave('sounds/leave.wav', 0.65),
  success('sounds/success.wav', 0.55),
  pop('sounds/pop.wav', 0.45),
  error('sounds/error.wav', 0.50),
  milestone('sounds/milestone.wav', 0.65);

  const AppSound(this.asset, this.volume);

  final String asset;
  final double volume;
}

/// Plays the app's sound cues unless the member turned sounds off.
class AppSounds {
  AppSounds._();

  static final AppSounds instance = AppSounds._();

  /// Plays [sound] on the shared player set. Safe to call without waiting.
  static void cue(AppSound sound) {
    unawaited(instance.play(sound));
  }

  static const String _prefsKey = 'sound_effects_v1';

  final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);

  final Map<AppSound, AudioPlayer> _players = <AppSound, AudioPlayer>{};
  final Set<AppSound> _contextSet = <AppSound>{};
  final Map<AppSound, Duration> _lastPlayed = <AppSound, Duration>{};
  final Stopwatch _clock = Stopwatch()..start();
  bool _loaded = false;

  /// Reads the saved sound choice. Call once before the app starts.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      enabled.value = prefs.getBool(_prefsKey) ?? true;
    } catch (_) {}
  }

  Future<void> setEnabled(bool value) async {
    if (enabled.value == value) return;
    enabled.value = value;
    if (value) await play(AppSound.pop);
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKey, value);
    } catch (_) {}
  }

  void toggle() => unawaited(setEnabled(!enabled.value));

  /// Plays [sound] if sounds are on. Calls for the same sound within 90 ms
  /// are merged into one.
  Future<void> play(AppSound sound) async {
    if (!enabled.value) return;
    final Duration now = _clock.elapsed;
    final Duration? last = _lastPlayed[sound];
    if (last != null && now - last < const Duration(milliseconds: 90)) return;
    _lastPlayed[sound] = now;
    try {
      final AudioPlayer player = _players.putIfAbsent(sound, () {
        final AudioPlayer p = AudioPlayer(playerId: 'sfx_${sound.name}');
        p.setReleaseMode(ReleaseMode.stop);
        return p;
      });
      if (!_contextSet.contains(sound)) {
        await player.setAudioContext(_cueContext());
        _contextSet.add(sound);
      }
      await player.stop();
      await player.play(AssetSource(sound.asset), volume: sound.volume);
    } catch (error) {
      debugPrint('SYSLOG: Sound cue skipped: $error');
    }
  }

  /// Mixes with the member's own music and keeps the cue short and light.
  /// The Android content type is sonification; iOS uses the ambient category,
  /// so the silent switch is respected.
  AudioContext _cueContext() {
    return AudioContext(
      android: const AudioContextAndroid(
        isSpeakerphoneOn: false,
        stayAwake: false,
        contentType: AndroidContentType.sonification,
        usageType: AndroidUsageType.notification,
        audioFocus: AndroidAudioFocus.none,
      ),
      iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
    );
  }
}
