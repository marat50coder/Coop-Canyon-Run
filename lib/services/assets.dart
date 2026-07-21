import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// Loads and caches all game images as [ui.Image] so they can be drawn on a
/// canvas and reused across the UI. Loading is done sequentially so a real
/// progress value can be reported to the splash screen.
class GameAssets {
  GameAssets._();
  static final GameAssets instance = GameAssets._();

  final Map<String, ui.Image> _images = {};
  bool _loaded = false;
  bool get isLoaded => _loaded;

  ui.Image? image(String key) => _images[key];

  /// Full list of (key, asset path) pairs to preload.
  List<MapEntry<String, String>> _manifest() {
    final entries = <MapEntry<String, String>>[];

    // Loading / branding
    entries.add(const MapEntry('vertical_loading',
        'assets/Vertical_Loading_Screen.webp'));
    entries.add(const MapEntry('horizontal_loading',
        'assets/Horizontal_Loading_Screen.webp'));
    entries.add(const MapEntry('game_name', 'assets/Game_Name.webp'));

    // Menu backgrounds (naming in the pack is swapped vs. shape):
    // the tall image is used for portrait, the wide one for landscape.
    entries.add(const MapEntry(
        'menu_bg_portrait', 'assets/horizontal_bg_universal_asset.webp'));
    entries.add(const MapEntry(
        'menu_bg_landscape', 'assets/verctical_bg_universal_asset.webp'));

    // Location backgrounds
    for (var i = 1; i <= 5; i++) {
      entries.add(MapEntry('bg_location$i', 'assets/bg_location${i}_asset.webp'));
    }

    // Per-location terrain platform art.
    for (var i = 1; i <= 5; i++) {
      entries.add(MapEntry('platform_loc$i', 'assets/sprites/platform_loc$i.png'));
    }

    // Chicken skins (stay + run)
    for (var i = 0; i < 12; i++) {
      final n = i.toString().padLeft(2, '0');
      entries.add(MapEntry('chicken_stay_$n', 'assets/sprites/chicken_stay_$n.png'));
      entries.add(MapEntry('chicken_run_$n', 'assets/sprites/chicken_run_$n.png'));
    }

    // Collectible items
    for (var i = 0; i < 18; i++) {
      final n = i.toString().padLeft(2, '0');
      entries.add(MapEntry('item_$n', 'assets/sprites/item_$n.png'));
    }

    // Universal crossing pieces (used as a fallback).
    for (final name in const [
      'cross_short_bridge',
      'cross_long_bridge',
      'cross_rope_bridge',
      'cross_rope_line',
      'cross_trampoline',
    ]) {
      entries.add(MapEntry(name, 'assets/sprites/$name.png'));
    }

    // Per-location crossing pieces so every biome has its own themed bridges,
    // rope and trampoline.
    for (var loc = 1; loc <= 5; loc++) {
      for (final base in const [
        'cross_short_bridge',
        'cross_long_bridge',
        'cross_rope_line',
        'cross_trampoline',
      ]) {
        entries.add(
            MapEntry('${base}_loc$loc', 'assets/sprites/${base}_loc$loc.png'));
      }
    }

    return entries;
  }

  /// Loads everything, reporting progress in the range 0..1.
  Future<void> loadAll(void Function(double progress) onProgress) async {
    if (_loaded) {
      onProgress(1.0);
      return;
    }
    final manifest = _manifest();
    final total = manifest.length;
    var done = 0;
    for (final entry in manifest) {
      try {
        _images[entry.key] = await _decode(entry.value);
      } catch (_) {
        // Skip a broken asset rather than crashing the whole app.
      }
      done++;
      onProgress(done / total);
    }
    _loaded = true;
  }

  Future<ui.Image> _decode(String path) async {
    final data = await rootBundle.load(path);
    final codec =
        await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }
}
