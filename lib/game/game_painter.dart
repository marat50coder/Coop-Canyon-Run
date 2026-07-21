import 'dart:math';

import 'package:flutter/material.dart';

import '../data/content.dart';
import '../services/assets.dart';
import '../services/player.dart';
import '../ui/theme.dart';
import 'game_controller.dart';

class GamePainter extends CustomPainter {
  GamePainter(this.game, {super.repaint});

  final GameController game;

  @override
  void paint(Canvas canvas, Size size) {
    _paintBackground(canvas, size);
    _paintClouds(canvas, size);

    // Chasm depth behind gaps.
    for (final p in game.platforms) {
      if (p.gapMethod == null) continue;
      _paintChasm(canvas, size, p);
    }

    // Platforms.
    for (final p in game.platforms) {
      _paintPlatform(canvas, size, p);
    }

    // Crossings over solved gaps.
    for (final p in game.platforms) {
      if (p.gapState == 1 && p.gapMethod != null) {
        _paintCrossing(canvas, size, p);
      }
    }

    // Collectibles.
    for (final c in game.collectibles) {
      if (c.collected) continue;
      _paintCollectible(canvas, c);
    }

    // Active-gap timing marker.
    _paintActiveMarker(canvas, size);

    // Dust behind the chicken.
    _paintParticles(canvas, kind: 0);

    // Chicken.
    _paintChicken(canvas, size);

    // Sparkles and floating score popups on top.
    _paintParticles(canvas, kind: 1);
    _paintPopups(canvas);

    _paintVignette(canvas, size);

    // Wrong choice flash.
    if (game.wrongFlash > 0) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = AppColors.danger.withValues(alpha: 0.28 * game.wrongFlash),
      );
    }
  }

  void _paintClouds(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.55);
    // A few soft clouds drifting slowly (slower than the background).
    const specs = [
      [0.12, 0.14, 1.0],
      [0.55, 0.09, 1.3],
      [0.85, 0.20, 0.8],
      [1.35, 0.12, 1.1],
    ];
    final span = size.width * 1.7;
    for (final s in specs) {
      final baseX = s[0] * span;
      final y = s[1] * size.height;
      final scale = s[2] * (size.width * 0.16);
      var x = (baseX - game.scroll * 0.06) % span;
      if (x < -scale) x += span;
      _cloud(canvas, Offset(x, y), scale, paint);
    }
  }

  void _cloud(Canvas canvas, Offset c, double r, Paint paint) {
    canvas.drawCircle(c, r * 0.5, paint);
    canvas.drawCircle(c + Offset(r * 0.5, r * 0.08), r * 0.38, paint);
    canvas.drawCircle(c + Offset(-r * 0.5, r * 0.1), r * 0.34, paint);
    canvas.drawCircle(c + Offset(r * 0.15, -r * 0.18), r * 0.34, paint);
  }

  void _paintParticles(Canvas canvas, {required int kind}) {
    for (final p in game.particles) {
      if (p.kind != kind) continue;
      final x = p.worldX - game.scroll;
      if (x < -30 || x > game.W + 30) continue;
      final fade = (1 - p.t).clamp(0.0, 1.0);
      final paint = Paint()..color = p.color.withValues(alpha: fade);
      if (p.kind == 1) {
        // sparkle: a little 4-point star as a rotated square
        canvas.save();
        canvas.translate(x, p.y);
        canvas.rotate(p.age * 6);
        final s = p.size * (0.6 + fade * 0.6);
        canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: s, height: s * 0.35),
            paint);
        canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: s * 0.35, height: s),
            paint);
        canvas.restore();
      } else {
        canvas.drawCircle(Offset(x, p.y), p.size * (0.6 + p.t * 0.8), paint);
      }
    }
  }

  void _paintPopups(Canvas canvas) {
    for (final p in game.popups) {
      final x = p.worldX - game.scroll;
      if (x < -60 || x > game.W + 60) continue;
      final fade = (1 - (p.age / 0.9)).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: p.text,
          style: TextStyle(
            fontSize: game.H * 0.028,
            fontWeight: FontWeight.w900,
            color: p.color.withValues(alpha: fade),
            shadows: [
              Shadow(
                  color: Colors.black.withValues(alpha: 0.5 * fade),
                  blurRadius: 3,
                  offset: const Offset(0, 1)),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, p.y - tp.height / 2));
    }
  }

  void _paintVignette(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 1.1,
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: 0.16),
          ],
          stops: const [0.65, 1.0],
        ).createShader(rect),
    );
  }

  void _sprite(Canvas canvas, String key, Rect dst,
      {double opacity = 1.0}) {
    final img = GameAssets.instance.image(key);
    if (img == null) return;
    final src = Rect.fromLTWH(
        0, 0, img.width.toDouble(), img.height.toDouble());
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Colors.white.withValues(alpha: opacity);
    canvas.drawImageRect(img, src, dst, paint);
  }

  void _paintBackground(Canvas canvas, Size size) {
    final key = 'bg_location${Player.instance.selectedLocation}';
    final img = GameAssets.instance.image(key) ??
        GameAssets.instance.image('bg_location1');
    if (img == null) {
      canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.sky);
      return;
    }
    final scale = size.height / img.height;
    final drawW = img.width * scale;
    final offset = (game.scroll * 0.3) % drawW;
    final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
    for (double x = -offset; x < size.width; x += drawW) {
      canvas.drawImageRect(
          img, src, Rect.fromLTWH(x, 0, drawW, size.height), Paint());
    }
  }

  void _paintChasm(Canvas canvas, Size size, Platform p) {
    final x0 = p.end - game.scroll;
    final w = p.gapWidth;
    if (x0 + w < 0 || x0 > size.width) return;
    final top = min(p.topY, game.baseTopY - game.elevation);
    final rect = Rect.fromLTWH(x0 - 6, top, w + 12, size.height - top);
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x00000000), Color(0x66301A0C), Color(0xAA20120A)],
        stops: [0.0, 0.4, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  // Fraction of each platform sprite's height where the walking surface sits.
  static const Map<int, double> _surfaceFrac = {
    1: 0.446,
    2: 0.438,
    3: 0.197,
    4: 0.03,
    5: 0.03,
  };

  // Base "rock" column colours per biome, matched to each platform sprite so
  // the depth below the art blends seamlessly.
  static const Map<int, List<Color>> _baseColors = {
    1: [AppColors.rock, AppColors.rockDark],
    2: [Color(0xFFB65C34), Color(0xFF6F3319)],
    3: [Color(0xFF8F8A7A), Color(0xFF565248)],
    4: [Color(0xFF9A6EAE), Color(0xFF533E68)],
    5: [Color(0xFFC49A5E), Color(0xFF7E5E32)],
  };

  void _paintPlatform(Canvas canvas, Size size, Platform p) {
    final x = p.worldStart - game.scroll;
    if (x + p.width < -40 || x > size.width + 40) return;
    final loc = Player.instance.selectedLocation;
    final img = GameAssets.instance.image('platform_loc$loc');
    final top = p.topY;
    final bottom = size.height + 4;

    if (img == null) {
      // Fallback: simple coloured column if the art failed to load.
      canvas.drawRect(Rect.fromLTWH(x, top, p.width, bottom - top),
          Paint()..color = AppColors.rock);
      return;
    }

    final aspect = img.height / img.width;
    final drawW = p.width;
    final drawH = drawW * aspect;
    final frac = _surfaceFrac[loc] ?? 0.2;
    final spriteTop = top - drawH * frac; // surface line lands on p.topY

    // --- Solid base column behind the sprite, filling depth to the bottom ---
    final colors = _baseColors[loc] ?? _baseColors[1]!;
    final colTop = top + drawH * 0.12;
    final colRect =
        Rect.fromLTWH(x + drawW * 0.06, colTop, drawW * 0.88, bottom - colTop);
    canvas.drawRect(
      colRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors[0], colors[1]],
        ).createShader(colRect),
    );
    // subtle strata on the base column
    final strata = Paint()
      ..color = colors[1].withValues(alpha: 0.4)
      ..strokeWidth = 2;
    for (int i = 1; i <= 3; i++) {
      final ly = colTop + (bottom - colTop) * i / 4;
      canvas.drawLine(
          Offset(colRect.left, ly), Offset(colRect.right, ly), strata);
    }

    // --- Platform art sprite (surface aligned to p.topY) ---
    final srcR =
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
    canvas.drawImageRect(
      img,
      srcR,
      Rect.fromLTWH(x, spriteTop, drawW, drawH),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  void _paintCrossing(Canvas canvas, Size size, Platform p) {
    final locKey =
        p.gapMethod!.assetForLocation(Player.instance.selectedLocation);
    final img = GameAssets.instance.image(locKey) ??
        GameAssets.instance.image(p.gapMethod!.asset);
    if (img == null) return;
    final key = GameAssets.instance.image(locKey) != null
        ? locKey
        : p.gapMethod!.asset;
    final x0 = p.end - game.scroll;
    final next = _nextTopY(p);
    final aspect = img.height / img.width;
    switch (p.gapMethod!) {
      case CrossMethod.shortBridge:
      case CrossMethod.longBridge:
        final w = p.gapWidth + 24;
        final h = w * aspect;
        final y = ((p.topY + next) / 2) - h * 0.35;
        // Bridge extends from the left edge as it is built.
        _sprite(canvas, key, Rect.fromLTWH(x0 - 12, y, w * p.buildAnim, h));
        break;
      case CrossMethod.rope:
        final w = p.gapWidth + 20;
        final h = w * aspect;
        final y = p.topY - h * 0.55;
        _sprite(canvas, key, Rect.fromLTWH(x0 - 10, y, w, h),
            opacity: p.buildAnim);
        break;
      case CrossMethod.trampoline:
        final w = p.gapWidth * 0.8;
        final h = w * aspect;
        final cx = x0 + p.gapWidth * 0.5;
        final y = max(p.topY, next) - h * 0.2;
        _sprite(canvas, key, Rect.fromLTWH(cx - w / 2, y, w, h),
            opacity: p.buildAnim);
        break;
    }
  }

  double _nextTopY(Platform gap) {
    final i = game.platforms.indexOf(gap);
    if (i >= 0 && i + 1 < game.platforms.length) {
      return game.platforms[i + 1].topY;
    }
    return gap.topY;
  }

  void _paintCollectible(Canvas canvas, Collectible c) {
    final x = c.worldX - game.scroll;
    if (x < -40 || x > game.W + 40) return;
    final phase = (game.scroll + c.worldX) * 0.02;
    final base = c.isEgg ? game.H * 0.075 : game.H * 0.055;
    final pulse = 1 + sin(phase * 1.6) * 0.06;
    final size = base * pulse;
    final key = c.isEgg ? 'item_01' : 'item_00';
    final bob = sin(phase) * 3;
    final center = Offset(x, c.y + bob);
    // soft glow
    canvas.drawCircle(
      center,
      base * 0.75,
      Paint()
        ..color = const Color(0xFFFFE082).withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    _sprite(canvas, key,
        Rect.fromCenter(center: center, width: size, height: size));
  }

  void _paintActiveMarker(Canvas canvas, Size size) {
    final gap = game.activeGap;
    if (gap == null || gap.gapMethod == null) return;
    final cx = gap.end - game.scroll + gap.gapWidth / 2;
    final baseY = gap.topY - game.H * 0.30;
    final bob = sin(game.scroll * 0.04) * 6;
    final marker = game.crossMarker ?? 0;
    final hot = marker >= GameController.goodLo && marker <= GameController.goodHi;

    // Rounded badge holding the required-method icon.
    const badge = 46.0;
    final center = Offset(cx, baseY + bob);
    final rect = Rect.fromCenter(center: center, width: badge, height: badge);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(12));
    // pulse glow when in the sweet spot
    if (hot) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.inflate(4), const Radius.circular(16)),
        Paint()
          ..color = AppColors.gold.withValues(alpha: 0.85)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
    canvas.drawRRect(
        rr, Paint()..color = Colors.white.withValues(alpha: 0.95));
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = hot ? AppColors.goldDark : AppColors.ink.withValues(alpha: 0.5),
    );

    final loc = Player.instance.selectedLocation;
    final img = GameAssets.instance.image(gap.gapMethod!.assetForLocation(loc)) ??
        GameAssets.instance.image(gap.gapMethod!.asset);
    if (img != null) {
      final iw = badge * 0.78;
      final ih = iw * (img.height / img.width);
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromCenter(center: center, width: iw, height: ih.clamp(0, badge * 0.8)),
        Paint()..filterQuality = FilterQuality.medium,
      );
    }

    // Little pointer under the badge.
    final path = Path()
      ..moveTo(cx - 8, center.dy + badge / 2)
      ..lineTo(cx + 8, center.dy + badge / 2)
      ..lineTo(cx, center.dy + badge / 2 + 12)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white.withValues(alpha: 0.95));
  }

  void _paintChicken(Canvas canvas, Size size) {
    final skin = Player.instance.selectedSkin;
    final key = 'chicken_run_${skin.toString().padLeft(2, '0')}';
    final img = GameAssets.instance.image(key);
    if (img == null) return;
    final h = game.H * 0.16;
    final w = h * (img.width / img.height);
    final running = game.state == GameState.running;
    final hop = running ? (sin(game.runPhase) * game.H * 0.012).abs() : 0.0;
    final bob = -hop;
    final cx = game.chickenScreenX;
    final cy = game.chickenY - h * 0.5 + bob;
    final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());

    // Ground shadow (stays on the ground, shrinks as the chicken hops).
    if (running) {
      final shrink = 1 - (hop / (game.H * 0.012)) * 0.35;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, game.chickenY + h * 0.02),
          width: w * 0.62 * shrink,
          height: h * 0.10 * shrink,
        ),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.16)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
    }

    canvas.save();
    canvas.translate(cx, cy);
    // slight running lean + squash for bounce
    final lean = running ? sin(game.runPhase) * 0.05 : 0.0;
    canvas.rotate(game.chickenRot + lean);
    final squash = running ? (1 + sin(game.runPhase * 2) * 0.03) : 1.0;
    canvas.drawImageRect(
      img,
      src,
      Rect.fromCenter(
          center: Offset.zero, width: w / squash, height: h * squash),
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) => true;
}
