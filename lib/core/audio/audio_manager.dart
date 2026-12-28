import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../features/progression/domain/store_progress.dart';

enum Sfx {
  bell, pickup, place, beep, scanError, receipt, register, coin, scale, bag,
  trolley, truck, greet, thanks, success, oops, sparkle, pop, door, boxOpen, mop,
}

extension on Sfx {
  String get file => switch (this) {
        Sfx.scanError => 'scan_error',
        Sfx.boxOpen => 'box_open',
        _ => name,
      };
}

/// Sound effects, background music, optional narration and haptics.
/// [AudioManager.silent] is used in tests and never touches plugins.
class AudioManager {
  AudioManager._(this._enabled);

  factory AudioManager.real() => AudioManager._(true);
  factory AudioManager.silent() => AudioManager._(false);

  final bool _enabled;
  GameSettings _settings = const GameSettings();
  final List<AudioPlayer> _pool = [];
  AudioPlayer? _music;
  FlutterTts? _tts;
  int _next = 0;
  bool _musicPlaying = false;
  final List<String> spoken = [];
  final List<Sfx> played = [];

  bool get _sfxOn => _settings.sfx && !_settings.masterMute;

  Future<void> init() async {
    if (!_enabled) return;
    try {
      await AudioPlayer.global.setAudioContext(AudioContextConfig(
        focus: AudioContextConfigFocus.mixWithOthers,
      ).build());
      for (var i = 0; i < 5; i++) {
        final p = AudioPlayer();
        await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setReleaseMode(ReleaseMode.stop);
        _pool.add(p);
      }
      _music = AudioPlayer();
      await _music!.setReleaseMode(ReleaseMode.loop);
      await _music!.setVolume(.35);
      _tts = FlutterTts();
      await _tts!.setSpeechRate(.45);
      await _tts!.setPitch(1.15);
    } catch (_) {
      // Audio is a nicety; the game works silently if a plugin is missing.
    }
  }

  void apply(GameSettings s) {
    _settings = s;
    final wantMusic = s.music && !s.masterMute;
    if (wantMusic && !_musicPlaying) {
      _musicPlaying = true;
      _music?.play(AssetSource('audio/music_loop.wav'));
    } else if (!wantMusic && _musicPlaying) {
      _musicPlaying = false;
      _music?.pause();
    }
    if (!s.voice || s.masterMute) _tts?.stop();
  }

  void pauseAll() {
    _music?.pause();
    _tts?.stop();
  }

  void resume() {
    if (_musicPlaying) _music?.resume();
  }

  void play(Sfx sfx) {
    played.add(sfx);
    if (played.length > 50) played.removeAt(0);
    if (!_enabled || !_sfxOn || _pool.isEmpty) return;
    final p = _pool[_next++ % _pool.length];
    p.stop().then((_) => p.play(AssetSource('audio/${sfx.file}.wav'), volume: .8)).catchError((_) {});
  }

  /// Optional spoken instructions (off by default; parents can enable).
  void say(String text) {
    spoken.add(text);
    if (!_enabled || !_settings.voice || _settings.masterMute) return;
    _tts?.stop();
    _tts?.speak(text).catchError((_) => null);
  }

  void tap() {
    if (_settings.haptics) HapticFeedback.selectionClick();
  }

  void bump() {
    if (_settings.haptics) HapticFeedback.lightImpact();
  }

  void dispose() {
    for (final p in _pool) {
      p.dispose();
    }
    _music?.dispose();
  }
}

final audioProvider = Provider<AudioManager>((ref) => AudioManager.silent());
