import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../data/content.dart';
import '../game/game_controller.dart';
import '../game/game_painter.dart';
import '../services/audio.dart';
import '../services/player.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

enum _Overlay { none, paused, gameOver }

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  final GameController _game = GameController();
  final ValueNotifier<int> _tick = ValueNotifier(0);
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _started = false;
  Size _lastSize = Size.zero;

  _Overlay _overlay = _Overlay.none;
  bool _committed = false;
  bool _isRecord = false;
  int _coinsEarned = 0;
  int _eggsEarned = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    AudioService.instance.playMusic(AudioService.ambience);
  }

  void _onTick(Duration elapsed) {
    final dt = _last == Duration.zero
        ? 0.0
        : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (_overlay == _Overlay.none) {
      _game.update(dt);
      _tick.value++;
      if (_game.state == GameState.gameOver && _overlay != _Overlay.gameOver) {
        _handleGameOver();
      }
    }
  }

  void _handleGameOver() {
    if (_committed) return;
    _committed = true;
    _coinsEarned = _game.coinsThisRun;
    _eggsEarned = _game.eggsThisRun;
    _isRecord = Player.instance.recordRun(
      distance: _game.distanceMeters,
      coinsThisRun: _game.coinsThisRun,
      eggsThisRun: _game.eggsThisRun,
      obstacles: _game.obstacles,
      trampolineUses: _game.trampolineUses,
      ropeUses: _game.ropeUses,
    );
    AudioService.instance.sfx(
        _isRecord ? AudioService.record : AudioService.complete);
    setState(() => _overlay = _Overlay.gameOver);
  }

  void _startIfNeeded(Size size) {
    if (_started) return;
    _started = true;
    _game.init(size);
    _last = Duration.zero;
    _ticker.start();
  }

  void _restart() {
    setState(() {
      _overlay = _Overlay.none;
      _committed = false;
      _isRecord = false;
    });
    _game.init(_lastSize == Size.zero
        ? MediaQuery.of(context).size
        : _lastSize);
    _last = Duration.zero;
    AudioService.instance.playMusic(AudioService.ambience);
  }

  void _pause() {
    if (_game.state != GameState.running) return;
    setState(() => _overlay = _Overlay.paused);
  }

  void _resume() => setState(() => _overlay = _Overlay.none);

  void _goHome() {
    _ticker.stop();
    AudioService.instance.playMusic(AudioService.ambience);
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_overlay == _Overlay.none && _game.state == GameState.running) {
          _pause();
        } else {
          _goHome();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.sky,
        body: LayoutBuilder(builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          _lastSize = size;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _startIfNeeded(size);
          });
          return Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: GamePainter(_game, repaint: _tick),
                  ),
                ),
              ),
              _buildHud(),
              _buildControls(),
              if (_overlay == _Overlay.paused) _buildPause(),
              if (_overlay == _Overlay.gameOver) _buildGameOver(),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildHud() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                RoundIconButton(icon: Icons.pause, onTap: _pause, size: 44),
                const Spacer(),
                AnimatedBuilder(
                  animation: _tick,
                  builder: (_, _) => Row(
                    children: [
                      _statPill(Icons.straighten, '${_game.distanceMeters} m'),
                      const SizedBox(width: 8),
                      _statPill(Icons.emoji_events,
                          '${Player.instance.bestDistance} m',
                          color: AppColors.gold),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            AnimatedBuilder(
              animation: _tick,
              builder: (_, _) => Row(
                children: [
                  CurrencyPill(iconKey: 'item_00', amount: _game.coinsThisRun),
                  const SizedBox(width: 8),
                  CurrencyPill(iconKey: 'item_01', amount: _game.eggsThisRun),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statPill(IconData icon, String text, {Color color = Colors.white}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color == Colors.white ? AppColors.ink : color),
          const SizedBox(width: 5),
          Text(text, style: AppText.body(15, weight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _buildControls() {
    return Align(
      alignment: Alignment.bottomCenter,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
          child: AnimatedBuilder(
            animation: _tick,
            builder: (_, _) {
              final required = _game.requiredMethod;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _TimingBar(
                    marker: _game.crossMarker,
                    goodLo: GameController.goodLo,
                    goodHi: GameController.goodHi,
                    perfectLo: GameController.perfectLo,
                    perfectHi: GameController.perfectHi,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _methodButton(CrossMethod.shortBridge,
                          const Color(0xFFB07C3F), required),
                      _methodButton(CrossMethod.longBridge,
                          const Color(0xFF8A5A2B), required),
                      _methodButton(CrossMethod.trampoline,
                          const Color(0xFFE0A320), required),
                      _methodButton(
                          CrossMethod.rope, const Color(0xFFC79A5B), required),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _methodButton(CrossMethod method, Color color, CrossMethod? required) {
    final isTarget = method == required;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            _game.attemptCross(method);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            height: 84,
            decoration: BoxDecoration(
              color: color.withValues(alpha: isTarget ? 1.0 : 0.85),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isTarget ? AppColors.gold : Colors.white,
                width: isTarget ? 4 : 3,
              ),
              boxShadow: [
                if (isTarget)
                  BoxShadow(
                    color: AppColors.gold.withValues(alpha: 0.8),
                    blurRadius: 16,
                    spreadRadius: 1,
                  ),
                BoxShadow(
                  color: Color.lerp(color, Colors.black, 0.4)!,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            foregroundDecoration: isTarget
                ? null
                : BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(18),
                  ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SpriteImage(
                    method.assetForLocation(Player.instance.selectedLocation),
                    height: 38),
                const SizedBox(height: 2),
                Text(
                  method.label,
                  textAlign: TextAlign.center,
                  style: AppText.title(12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPause() {
    return _overlayScrim(
      child: Panel(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Paused', style: AppText.title(30, color: AppColors.ink)),
            const SizedBox(height: 16),
            CartoonButton(
                label: 'Resume', width: 220, icon: Icons.play_arrow, onTap: _resume),
            const SizedBox(height: 12),
            CartoonButton(
                label: 'Restart',
                width: 220,
                color: AppColors.gold,
                icon: Icons.refresh,
                onTap: _restart),
            const SizedBox(height: 12),
            _SoundToggles(),
            const SizedBox(height: 12),
            CartoonButton(
                label: 'Home',
                width: 220,
                color: AppColors.danger,
                icon: Icons.home,
                onTap: _goHome),
          ],
        ),
      ),
    );
  }

  Widget _buildGameOver() {
    return _overlayScrim(
      child: Panel(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_isRecord ? 'New Record!' : 'Game Over',
                style: AppText.title(30,
                    color: _isRecord ? AppColors.goldDark : AppColors.ink)),
            const SizedBox(height: 14),
            _resultRow(Icons.straighten, 'Distance', '${_game.distanceMeters} m'),
            _resultRow(Icons.emoji_events, 'Best', '${Player.instance.bestDistance} m'),
            _resultRow(Icons.monetization_on, 'Coins', '+$_coinsEarned'),
            if (_eggsEarned > 0)
              _resultRow(Icons.egg, 'Golden Eggs', '+$_eggsEarned'),
            const SizedBox(height: 18),
            CartoonButton(
                label: 'Retry', width: 220, icon: Icons.refresh, onTap: _restart),
            const SizedBox(height: 12),
            CartoonButton(
                label: 'Home',
                width: 220,
                color: AppColors.danger,
                icon: Icons.home,
                onTap: _goHome),
          ],
        ),
      ),
    );
  }

  Widget _resultRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.rock, size: 22),
          const SizedBox(width: 8),
          SizedBox(
            width: 150,
            child: Text(label, style: AppText.body(18)),
          ),
          Text(value, style: AppText.body(18, weight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _overlayScrim({required Widget child}) {
    return Positioned.fill(
      child: Container(
        color: Colors.black54,
        alignment: Alignment.center,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: child,
        ),
      ),
    );
  }
}

/// Approach/timing bar shown above the crossing buttons. The marker sweeps
/// left->right as the chicken nears the gap; hit the sweet spot for success.
class _TimingBar extends StatelessWidget {
  const _TimingBar({
    required this.marker,
    required this.goodLo,
    required this.goodHi,
    required this.perfectLo,
    required this.perfectHi,
  });

  final double? marker;
  final double goodLo;
  final double goodHi;
  final double perfectLo;
  final double perfectHi;

  @override
  Widget build(BuildContext context) {
    final active = marker != null;
    return AnimatedOpacity(
      opacity: active ? 1 : 0.0,
      duration: const Duration(milliseconds: 150),
      child: SizedBox(
        height: 30,
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          const h = 22.0;
          final m = (marker ?? 0).clamp(0.0, 1.0);
          final inSweet = m >= goodLo && m <= goodHi;
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: h,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white24, width: 1),
                ),
              ),
              Positioned(
                left: goodLo * w,
                width: (goodHi - goodLo) * w,
                height: h,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF6BCB4E).withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              Positioned(
                left: perfectLo * w,
                width: (perfectHi - perfectLo) * w,
                height: h,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
              Positioned(
                left: (m * w - 3).clamp(0.0, w - 6),
                child: Container(
                  width: 6,
                  height: h + 8,
                  decoration: BoxDecoration(
                    color: inSweet ? Colors.white : const Color(0xFFFF6E6E),
                    borderRadius: BorderRadius.circular(3),
                    boxShadow: const [
                      BoxShadow(color: Colors.black54, blurRadius: 4),
                    ],
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _SoundToggles extends StatefulWidget {
  @override
  State<_SoundToggles> createState() => _SoundTogglesState();
}

class _SoundTogglesState extends State<_SoundToggles> {
  @override
  Widget build(BuildContext context) {
    final p = Player.instance;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _toggle(p.soundOn ? Icons.volume_up : Icons.volume_off, () {
          p.setSound(!p.soundOn);
          setState(() {});
        }),
        const SizedBox(width: 16),
        _toggle(p.musicOn ? Icons.music_note : Icons.music_off, () {
          p.setMusic(!p.musicOn);
          AudioService.instance.refreshMusic();
          setState(() {});
        }),
      ],
    );
  }

  Widget _toggle(IconData icon, VoidCallback onTap) {
    return RoundIconButton(icon: icon, onTap: onTap, size: 52);
  }
}
