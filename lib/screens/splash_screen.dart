import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/assets.dart';
import '../services/audio.dart';
import '../services/player.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'main_menu_screen.dart';

/// Splash / loading screen. Progress is tied to the real initialization work:
/// player storage, audio setup and sequential decoding of every game image.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  double _target = 0; // real progress 0..1
  double _display = 0; // smoothed progress shown on the bar
  int _dots = 0;
  bool _navigated = false;

  Timer? _uiTimer;
  DateTime _startTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _startTime = DateTime.now();
    _uiTimer = Timer.periodic(const Duration(milliseconds: 60), _onUiTick);
    // Kick off loading after the first frame so the splash renders instantly.
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  void _onUiTick(Timer t) {
    // animated dots
    _dots = (_dots + 1) % 4;
    // ease the visible bar toward the real target
    _display += (_target - _display) * 0.25;
    if (_display > 0.995) _display = _target;
    if (mounted) setState(() {});
    _maybeFinish();
  }

  Future<void> _initialize() async {
    try {
      await Player.instance.init();
      _target = 0.08;
      await AudioService.instance.init();
      _target = 0.12;
      await GameAssets.instance.loadAll((p) {
        // assets take the remaining 88% of the bar
        _target = 0.12 + p * 0.88;
      });
      _target = 1.0;
    } catch (_) {
      // Even if something fails to load, let the player into the menu.
      _target = 1.0;
    }
  }

  void _maybeFinish() {
    if (_navigated) return;
    final elapsed = DateTime.now().difference(_startTime);
    final ready = _target >= 1.0 && _display >= 0.999;
    if (ready && elapsed >= const Duration(milliseconds: 1000)) {
      _navigated = true;
      _uiTimer?.cancel();
      SystemChrome.setPreferredOrientations(
          [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
      AudioService.instance.playMusic(AudioService.ambience);
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const MainMenuScreen()),
      );
    }
  }

  @override
  void dispose() {
    _uiTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.sky,
      body: OrientationBuilder(
        builder: (context, orientation) {
          final isPortrait = orientation == Orientation.portrait;
          final bg = isPortrait
              ? 'assets/Vertical_Loading_Screen.webp'
              : 'assets/Horizontal_Loading_Screen.webp';
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                bg,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    Container(decoration: skyGradient()),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.only(
                      bottom: isPortrait ? 70 : 30, left: 32, right: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Loading${'.' * _dots}',
                        style: AppText.title(24),
                      ),
                      const SizedBox(height: 12),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: FillBar(value: _display, height: 24),
                      ),
                      const SizedBox(height: 8),
                      Text('${(_display * 100).round()}%',
                          style: AppText.title(16)),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
