import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../screens/splash_screen.dart';
import '../core/run_models.dart';
import '../run_gate.dart';
import 'no_link_page.dart';
import 'push_prompt.dart';
import 'web_shell.dart';

/// Gray-flow launch screen: shows the loading art while [RunGate.decide] runs
/// the attribution → config pipeline, then routes to the WebView portal (gray)
/// or hands off to the native game splash (organic / gate disabled).
///
/// This IS the gray splash — the white game has its own [SplashScreen] that
/// preloads game assets, so the organic path forwards straight to it.
class RunLaunchScreen extends StatefulWidget {
  const RunLaunchScreen({super.key, this.gate});

  final RunGate? gate;

  @override
  State<RunLaunchScreen> createState() => _RunLaunchScreenState();
}

class _RunLaunchScreenState extends State<RunLaunchScreen> {
  double _gateProgress = 0;
  TrailTarget? _target;
  bool _started = false;
  bool _navigating = false;
  late final DateTime _startTime;
  Timer? _hardDeadline;
  static const Duration _minSplash = Duration(milliseconds: 1400);

  @override
  void initState() {
    super.initState();
    _startTime = DateTime.now();
    SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    // Safety net: navigate even if something hangs.
    _hardDeadline = Timer(const Duration(seconds: 8), () {
      if (mounted && !_navigating) _maybeNavigate();
    });
  }

  @override
  void dispose() {
    _hardDeadline?.cancel();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _resolve();
    }
  }

  Future<void> _resolve() async {
    final gate = widget.gate;
    if (gate == null) {
      _target = const LocalTarget();
      _gateProgress = 1;
      _maybeNavigate();
      return;
    }
    try {
      _target = await gate.decide(
        onProgress: (value) {
          if (mounted) setState(() => _gateProgress = value.clamp(0.0, 1.0));
        },
      );
    } catch (_) {
      _target = const LocalTarget();
    }
    if (mounted) setState(() => _gateProgress = 1);
    _hardDeadline?.cancel();
    _maybeNavigate();
  }

  Future<void> _maybeNavigate() async {
    if (_navigating || _target == null) return;
    final elapsed = DateTime.now().difference(_startTime);
    if (elapsed < _minSplash) {
      await Future<void>.delayed(_minSplash - elapsed);
    }
    if (!mounted || _navigating) return;
    _navigating = true;
    SystemChrome.setPreferredOrientations(
      const <DeviceOrientation>[DeviceOrientation.portraitUp],
    );
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    await _openTarget(_target!);
  }

  Future<void> _openTarget(TrailTarget target) async {
    final gate = widget.gate;

    // Organic / gate disabled → hand off to the native game splash.
    if (target is LocalTarget || gate == null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const SplashScreen()),
      );
      return;
    }

    if (target is OfflineTarget) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => NoLinkPage(
            probe: gate.probe,
            retryBuilder: (_) => RunLaunchScreen(gate: gate),
          ),
        ),
      );
      return;
    }

    if (target is RemoteTarget) {
      Widget portalBuilder(BuildContext _) => WebShell(
        url: target.url,
        coldLaunch: target.coldLaunch,
        vault: gate.vault,
        probe: gate.probe,
        push: gate.push,
        agent: gate.agent,
      );

      if (gate.vault.shouldShowPushInvite &&
          await gate.push.canOfferPermission()) {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => PushPrompt(
              vault: gate.vault,
              push: gate.push,
              nextBuilder: portalBuilder,
            ),
          ),
        );
      } else {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: portalBuilder),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final orientation = MediaQuery.of(context).orientation;
    final isLandscape = orientation == Orientation.landscape;
    final asset = isLandscape
        ? 'assets/Horizontal_Loading_Screen.webp'
        : 'assets/Vertical_Loading_Screen.webp';
    final screenW = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: const Color(0xFF7EC0EE),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            asset,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) =>
                Container(color: const Color(0xFF7EC0EE)),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: EdgeInsets.only(bottom: isLandscape ? 18 : 56),
                child: _LaunchBar(
                  progress: _progress,
                  width: isLandscape ? screenW * 0.42 : screenW * 0.74,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  double get _progress => _gateProgress.clamp(0.0, 1.0);
}

class _LaunchBar extends StatelessWidget {
  const _LaunchBar({required this.progress, required this.width});

  final double progress;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: width,
          height: 22,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF5A2E17), width: 2.5),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Colors.black26,
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TweenAnimationBuilder<double>(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOut,
                  tween: Tween<double>(begin: 0, end: progress.clamp(0.0, 1.0)),
                  builder: (context, value, _) {
                    return FractionallySizedBox(
                      widthFactor: value <= 0 ? 0.001 : value,
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: <Color>[
                              Color(0xFFFF8A2E),
                              Color(0xFFFFCB47),
                              Color(0xFF7EE05B),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
