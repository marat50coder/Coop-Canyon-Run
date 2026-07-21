import 'package:audioplayers/audioplayers.dart';

import 'player.dart';

/// Thin wrapper around audioplayers. All calls are wrapped so audio never
/// crashes gameplay, and playback respects the player's sound/music settings.
class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  final List<AudioPlayer> _sfxPool =
      List.generate(5, (i) => AudioPlayer(playerId: 'sfx_$i'));
  int _sfxIndex = 0;
  final AudioPlayer _music = AudioPlayer(playerId: 'music');

  bool _initialized = false;
  String? _currentMusic;

  static const jump = 'sounds/jump_asset.mp3';
  static const land = 'sounds/Landing_asset.mp3';
  static const coin = 'sounds/pickup_coin_asset.mp3';
  static const trampoline = 'sounds/trampoline_bounce_asset.mp3';
  static const rope = 'sounds/rope_swing_asset.mp3';
  static const build = 'sounds/building_asset.mp3';
  static const gameOver = 'sounds/game_over_asset.mp3';
  static const record = 'sounds/new_record_asset.mp3';
  static const complete = 'sounds/complete_lvl_asset.mp3';
  static const ambience = 'sounds/Canyon_atmosphere_asset.mp3';

  Future<void> init() async {
    if (_initialized) return;
    try {
      // Our audio assets live under `sounds/`, so clear the default prefix.
      AudioCache.instance.prefix = '';
      for (final p in _sfxPool) {
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setPlayerMode(PlayerMode.lowLatency);
      }
      await _music.setReleaseMode(ReleaseMode.loop);
      _initialized = true;
    } catch (_) {}
  }

  Future<void> sfx(String asset, {double volume = 1.0}) async {
    if (!Player.instance.soundOn) return;
    try {
      final p = _sfxPool[_sfxIndex];
      _sfxIndex = (_sfxIndex + 1) % _sfxPool.length;
      await p.stop();
      await p.setVolume(volume);
      await p.play(AssetSource(asset));
    } catch (_) {}
  }

  Future<void> playMusic(String asset, {double volume = 0.35}) async {
    if (!Player.instance.musicOn) {
      _currentMusic = asset;
      return;
    }
    if (_currentMusic == asset) {
      // already the desired track; make sure it is playing
      try {
        if (_music.state != PlayerState.playing) {
          await _music.resume();
        }
      } catch (_) {}
      return;
    }
    _currentMusic = asset;
    try {
      await _music.stop();
      await _music.setVolume(volume);
      await _music.play(AssetSource(asset));
    } catch (_) {}
  }

  Future<void> stopMusic() async {
    try {
      await _music.stop();
    } catch (_) {}
  }

  /// Re-applies the music setting after it is toggled.
  Future<void> refreshMusic() async {
    try {
      if (Player.instance.musicOn) {
        if (_currentMusic != null) {
          final track = _currentMusic;
          _currentMusic = null;
          await playMusic(track!);
        }
      } else {
        await _music.stop();
      }
    } catch (_) {}
  }
}
