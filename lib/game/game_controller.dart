import 'dart:math';

import 'package:flutter/material.dart';

import '../data/content.dart';
import '../services/audio.dart';

enum GameState { running, dead, gameOver }

/// A terrain platform and the gap that follows it.
class Platform {
  Platform(this.worldStart, this.width, this.topY);

  double worldStart;
  double width;
  double topY;

  // Gap following this platform.
  double gapWidth = 0;
  CrossMethod? gapMethod;
  int gapState = 0; // 0 pending, 1 solved, 2 failed
  double buildAnim = 0; // 0..1 crossing reveal
  bool counted = false;
  bool perfect = false; // timed within the perfect window

  double get end => worldStart + width;
}

class Collectible {
  Collectible(this.worldX, this.y, this.isEgg);
  final double worldX;
  final double y;
  final bool isEgg;
  bool collected = false;
}

/// Pure game logic for the decision-based canyon runner.
/// Rendered by [GamePainter]; ticked by the game screen.
class GameController {
  GameController();

  final Random _rng = Random();

  // Canvas metrics (updated every frame).
  double W = 0;
  double H = 0;

  GameState state = GameState.running;
  final List<Platform> platforms = [];
  final List<Collectible> collectibles = [];
  final List<Particle> particles = [];
  final List<Popup> popups = [];
  double _dustTimer = 0;

  double scroll = 0;
  double _deathTimer = 0;

  // Chicken
  double chickenY = 0;
  double chickenRot = 0;
  double runPhase = 0;
  double _fallVel = 0;
  Platform? _current;

  // Session stats
  int distanceMeters = 0;
  int coinsThisRun = 0;
  int eggsThisRun = 0;
  int obstacles = 0;
  int trampolineUses = 0;
  int ropeUses = 0;

  // Visual feedback
  double _flashWrong = 0;
  double get wrongFlash => _flashWrong;

  double get baseTopY => H * 0.60;
  double get elevation => H * 0.135;
  double get chickenScreenX => W * 0.30;
  double get chickenWorldX => scroll + chickenScreenX;
  double get pxPerMeter => W * 0.06;

  double get speed {
    final mul = 1 + (min(distanceMeters, 3500) / 3500) * 1.35;
    return W * 0.52 * mul;
  }

  bool get isDead => state != GameState.running;

  void init(Size size) {
    W = size.width;
    H = size.height;
    platforms.clear();
    collectibles.clear();
    particles.clear();
    popups.clear();
    _dustTimer = 0;
    scroll = 0;
    _deathTimer = 0;
    _fallVel = 0;
    chickenRot = 0;
    runPhase = 0;
    distanceMeters = 0;
    coinsThisRun = 0;
    eggsThisRun = 0;
    obstacles = 0;
    trampolineUses = 0;
    ropeUses = 0;
    state = GameState.running;

    // Long, safe starting platform.
    final first = Platform(-W * 0.3, W * 1.25, baseTopY);
    platforms.add(first);
    _current = first;
    chickenY = baseTopY;
    _spawnAhead();
  }

  void updateMetrics(Size size) {
    // Keep gameplay stable if the view is only slightly re-measured.
    if (W == 0 || H == 0) {
      init(size);
    } else {
      W = size.width;
      H = size.height;
    }
  }

  CrossMethod _randomMethod() {
    final r = _rng.nextDouble();
    if (r < 0.30) return CrossMethod.shortBridge;
    if (r < 0.55) return CrossMethod.longBridge;
    if (r < 0.78) return CrossMethod.trampoline;
    return CrossMethod.rope;
  }

  double _gapWidthFor(CrossMethod m) {
    switch (m) {
      case CrossMethod.shortBridge:
        return W * 0.12;
      case CrossMethod.longBridge:
        return W * 0.26;
      case CrossMethod.trampoline:
        return W * 0.16;
      case CrossMethod.rope:
        return W * 0.34;
    }
  }

  void _spawnAhead() {
    while (platforms.last.end < scroll + W * 2.2) {
      final prev = platforms.last;
      final method = _randomMethod();
      prev.gapMethod = method;
      prev.gapWidth = _gapWidthFor(method);
      prev.gapState = 0;
      prev.buildAnim = 0;
      prev.counted = false;

      final newTopY =
          method == CrossMethod.trampoline ? baseTopY - elevation : baseTopY;
      final newWidth = W * (0.30 + _rng.nextDouble() * 0.16);
      final newStart = prev.end + prev.gapWidth;
      final plat = Platform(newStart, newWidth, newTopY);
      platforms.add(plat);

      _scatterCollectibles(prev, plat);
    }
  }

  void _scatterCollectibles(Platform gapOwner, Platform plat) {
    // Coins along the new platform.
    final count = 2 + _rng.nextInt(3);
    for (var i = 0; i < count; i++) {
      final x = plat.worldStart + plat.width * (0.2 + 0.6 * i / count);
      collectibles.add(Collectible(x, plat.topY - H * 0.11, false));
    }
    // Coin arc above the gap for jumpy crossings.
    if (gapOwner.gapMethod == CrossMethod.trampoline ||
        gapOwner.gapMethod == CrossMethod.rope) {
      for (var i = 1; i <= 3; i++) {
        final t = i / 4;
        final x = gapOwner.end + gapOwner.gapWidth * t;
        final dir = gapOwner.gapMethod == CrossMethod.trampoline ? -1 : 0.6;
        final y = gapOwner.topY - H * 0.10 - sin(pi * t) * H * 0.14 * dir;
        collectibles.add(Collectible(x, y, false));
      }
    }
    // Rare golden egg.
    if (_rng.nextDouble() < 0.10) {
      collectibles.add(Collectible(
          plat.worldStart + plat.width * 0.5, plat.topY - H * 0.18, true));
    }
  }

  void _cull() {
    platforms.removeWhere(
        (p) => p != _current && p.end < scroll - W * 0.5);
    collectibles.removeWhere((c) => c.worldX < scroll - W * 0.5);
  }

  // Timing window (as a fraction of the approach bar 0..1). The marker sweeps
  // left->right as the chicken nears the gap; the player must tap the correct
  // method while it is inside the sweet spot.
  static const double goodLo = 0.52;
  static const double goodHi = 0.90;
  static const double perfectLo = 0.66;
  static const double perfectHi = 0.80;

  double get _reactRange => W * 0.95;

  /// The next unresolved gap that the player may act on right now.
  Platform? get activeGap {
    for (final p in platforms) {
      if (p.gapMethod == null) continue;
      if (p.gapState == 0 && p.end >= chickenWorldX - W * 0.05) {
        // reactable only when reasonably close
        if (p.end - chickenWorldX <= _reactRange) return p;
        return null;
      }
    }
    return null;
  }

  /// 0..1 position of the timing marker for the active gap, or null if none.
  double? get crossMarker {
    final g = activeGap;
    if (g == null) return null;
    return (1 - (g.end - chickenWorldX) / _reactRange).clamp(0.0, 1.0);
  }

  CrossMethod? get requiredMethod => activeGap?.gapMethod;

  void attemptCross(CrossMethod m) {
    if (state != GameState.running) return;
    final gap = activeGap;
    if (gap == null || gap.gapState != 0) return;

    // Wrong method for this gap -> fail.
    if (m != gap.gapMethod) {
      gap.gapState = 2;
      _flashWrong = 1.0;
      return;
    }

    final pos = (1 - (gap.end - chickenWorldX) / _reactRange).clamp(0.0, 1.0);
    // Mistimed (too early or too late) -> fail.
    if (pos < goodLo || pos > goodHi) {
      gap.gapState = 2;
      _flashWrong = 1.0;
      _addPopup(chickenWorldX, chickenY - H * 0.12,
          pos < goodLo ? 'TOO EARLY' : 'TOO LATE', const Color(0xFFFF8A80));
      return;
    }

    // Success.
    gap.gapState = 1;
    gap.perfect = pos >= perfectLo && pos <= perfectHi;
    if (gap.perfect) {
      _addPopup(chickenWorldX, chickenY - H * 0.16, 'PERFECT!',
          const Color(0xFFFFE082));
    }
    switch (m) {
      case CrossMethod.shortBridge:
      case CrossMethod.longBridge:
        AudioService.instance.sfx(AudioService.build);
        break;
      case CrossMethod.trampoline:
        AudioService.instance.sfx(AudioService.trampoline);
        break;
      case CrossMethod.rope:
        AudioService.instance.sfx(AudioService.rope);
        break;
    }
  }

  void update(double dt) {
    dt = dt.clamp(0.0, 0.05);
    if (_flashWrong > 0) _flashWrong = max(0, _flashWrong - dt * 2);

    if (state == GameState.running) {
      scroll += speed * dt;
      runPhase += dt * (8 + speed / W * 6);
      distanceMeters = (scroll / pxPerMeter).floor();
      _spawnAhead();
      _cull();
      _updateChicken(dt);
      _updateBuilds(dt);
      _collect();
      _spawnDust(dt);
    } else if (state == GameState.dead) {
      _deathTimer += dt;
      _fallVel += H * 2.4 * dt;
      chickenY += _fallVel * dt;
      chickenRot += dt * 6;
      if (_deathTimer > 0.9) {
        state = GameState.gameOver;
      }
    }
    _updateEffects(dt);
  }

  // ---- Visual effects ----
  void _updateEffects(double dt) {
    for (final p in particles) {
      p.age += dt;
      p.worldX += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += p.gravity * dt;
    }
    particles.removeWhere((p) => p.age >= p.life);
    for (final p in popups) {
      p.age += dt;
      p.y -= H * 0.35 * dt;
    }
    popups.removeWhere((p) => p.age >= 0.9);
  }

  void _spawnDust(double dt) {
    if (_current == null) return;
    _dustTimer += dt;
    if (_dustTimer < 0.09) return;
    _dustTimer = 0;
    particles.add(Particle(
      worldX: chickenWorldX - W * 0.03,
      y: chickenY - H * 0.005,
      vx: -speed * 0.15 - _rng.nextDouble() * 20,
      vy: -H * 0.04 - _rng.nextDouble() * H * 0.03,
      gravity: H * 0.15,
      life: 0.5,
      size: H * (0.012 + _rng.nextDouble() * 0.012),
      color: const Color(0xFFE8CBA0),
      kind: 0,
    ));
  }

  void _spawnSparkles(double worldX, double y, Color color, int n) {
    for (var i = 0; i < n; i++) {
      final a = _rng.nextDouble() * pi * 2;
      final sp = H * (0.05 + _rng.nextDouble() * 0.12);
      particles.add(Particle(
        worldX: worldX,
        y: y,
        vx: cos(a) * sp,
        vy: sin(a) * sp - H * 0.05,
        gravity: H * 0.35,
        life: 0.45 + _rng.nextDouble() * 0.25,
        size: H * (0.01 + _rng.nextDouble() * 0.012),
        color: color,
        kind: 1,
      ));
    }
  }

  void _addPopup(double worldX, double y, String text, Color color) {
    popups.add(Popup(worldX: worldX, y: y, text: text, color: color));
  }

  Platform? _platformUnder(double wx) {
    for (final p in platforms) {
      if (wx >= p.worldStart && wx <= p.end) return p;
    }
    return null;
  }

  Platform? _gapOwner(double wx) {
    for (var i = 0; i < platforms.length; i++) {
      final p = platforms[i];
      if (wx > p.end && wx < p.end + p.gapWidth) return p;
    }
    return null;
  }

  void _updateChicken(double dt) {
    final wx = chickenWorldX;
    final onPlat = _platformUnder(wx);
    if (onPlat != null) {
      chickenY = onPlat.topY;
      chickenRot = 0;
      if (_current != null && onPlat != _current && !_current!.counted) {
        if (_current!.gapState == 1) _countClear(_current!);
      }
      _current = onPlat;
      return;
    }

    final gap = _gapOwner(wx);
    if (gap == null) {
      // Between spawns shouldn't happen; keep last height.
      return;
    }
    if (gap.gapState == 1) {
      final next = _platformAfter(gap);
      final t = ((wx - gap.end) / gap.gapWidth).clamp(0.0, 1.0);
      chickenY = _crossingY(gap, next, t);
      chickenRot = gap.gapMethod == CrossMethod.rope
          ? sin(pi * t) * 0.18
          : 0;
    } else {
      _triggerDeath();
    }
  }

  Platform _platformAfter(Platform gap) {
    final i = platforms.indexOf(gap);
    if (i >= 0 && i + 1 < platforms.length) return platforms[i + 1];
    return gap;
  }

  double _crossingY(Platform gap, Platform next, double t) {
    final base = gap.topY + (next.topY - gap.topY) * t;
    switch (gap.gapMethod!) {
      case CrossMethod.shortBridge:
        return base + sin(pi * t) * H * 0.015;
      case CrossMethod.longBridge:
        return base + sin(pi * t) * H * 0.025;
      case CrossMethod.trampoline:
        return base - sin(pi * t) * H * 0.24;
      case CrossMethod.rope:
        return base + sin(pi * t) * H * 0.04;
    }
  }

  void _updateBuilds(double dt) {
    for (final p in platforms) {
      if (p.gapState == 1 && p.buildAnim < 1) {
        p.buildAnim = min(1, p.buildAnim + dt * 5);
      }
    }
  }

  void _countClear(Platform gap) {
    gap.counted = true;
    obstacles++;
    final reward = gap.perfect ? 15 : 5;
    coinsThisRun += reward;
    switch (gap.gapMethod) {
      case CrossMethod.trampoline:
        trampolineUses++;
        break;
      case CrossMethod.rope:
        ropeUses++;
        break;
      default:
        break;
    }
    _addPopup(chickenWorldX, chickenY - H * 0.14, '+$reward',
        gap.perfect ? const Color(0xFFFFE082) : const Color(0xFFB6F09B));
    AudioService.instance.sfx(AudioService.land, volume: 0.6);
  }

  void _collect() {
    final wx = chickenWorldX;
    for (final c in collectibles) {
      if (c.collected) continue;
      if (wx >= c.worldX - W * 0.04 &&
          wx <= c.worldX + W * 0.06 &&
          (chickenY - c.y).abs() < H * 0.14) {
        c.collected = true;
        if (c.isEgg) {
          eggsThisRun++;
          _spawnSparkles(c.worldX, c.y, const Color(0xFFFFD54F), 14);
          _addPopup(c.worldX, c.y, '+1 EGG', const Color(0xFFFFF3D6));
        } else {
          coinsThisRun += 10;
          _spawnSparkles(c.worldX, c.y, const Color(0xFFFFD54F), 8);
          _addPopup(c.worldX, c.y, '+10', const Color(0xFFFFE082));
        }
        AudioService.instance.sfx(AudioService.coin, volume: 0.7);
      }
    }
  }

  void _triggerDeath() {
    if (state != GameState.running) return;
    state = GameState.dead;
    _fallVel = -H * 0.2;
    _spawnSparkles(chickenWorldX, chickenY - H * 0.06,
        const Color(0xFFFFFFFF), 12);
    AudioService.instance.sfx(AudioService.gameOver);
  }
}

/// Lightweight particle for dust (kind 0) and sparkles (kind 1).
class Particle {
  Particle({
    required this.worldX,
    required this.y,
    required this.vx,
    required this.vy,
    required this.gravity,
    required this.life,
    required this.size,
    required this.color,
    required this.kind,
  });

  double worldX;
  double y;
  double vx;
  double vy;
  double gravity;
  double life;
  double age = 0;
  double size;
  Color color;
  int kind;

  double get t => (age / life).clamp(0.0, 1.0);
}

/// Floating score text anchored in the world.
class Popup {
  Popup({
    required this.worldX,
    required this.y,
    required this.text,
    required this.color,
  });

  final double worldX;
  double y;
  final String text;
  final Color color;
  double age = 0;
}
