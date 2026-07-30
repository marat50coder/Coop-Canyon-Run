import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../screens/splash_screen.dart';
import '../core/route_models.dart';
import '../path_warden.dart';
import 'notif_pitch.dart';
import 'offline_pane.dart';
import 'portal_view.dart';

/// Gray-flow launch screen: shows the loading art while [PathWarden.decide]
/// runs the attribution → config pipeline, then routes to the WebView portal
/// (gray) or hands off to the native game splash (organic / gate disabled).
///
/// This IS the gray splash — the white game has its own [SplashScreen] that
/// preloads game assets, so the organic path forwards straight to it.
class IgnitionScreen extends StatefulWidget {
  const IgnitionScreen({super.key, this.warden});

  final PathWarden? warden;

  @override
  State<IgnitionScreen> createState() => _IgnitionScreenState();
}

class _IgnitionScreenState extends State<IgnitionScreen> {
  static const Duration _minSplash = Duration(milliseconds: 1400);
  static const Duration _watchdog = Duration(seconds: 8);

  double _progress = 0;
  RouteChoice? _choice;
  bool _resolveStarted = false;
  bool _routing = false;
  late final DateTime _startedAt;
  Timer? _deadline;

  @override
  void initState() {
    super.initState();
    _startedAt = DateTime.now();
    SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    // Safety net: navigate even if something hangs.
    _deadline = Timer(_watchdog, () {
      if (mounted && !_routing) _maybeNavigate();
    });
  }

  @override
  void dispose() {
    _deadline?.cancel();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_resolveStarted) {
      _resolveStarted = true;
      _resolve();
    }
  }

  Future<void> _resolve() async {
    final warden = widget.warden;
    if (warden == null) {
      _choice = const NativeChoice();
      _progress = 1;
      _maybeNavigate();
      return;
    }
    try {
      _choice = await warden.decide(
        onProgress: (value) {
          if (mounted) setState(() => _progress = value.clamp(0.0, 1.0));
        },
      );
    } catch (_) {
      _choice = const NativeChoice();
    }
    if (mounted) setState(() => _progress = 1);
    _deadline?.cancel();
    _maybeNavigate();
  }

  Future<void> _maybeNavigate() async {
    if (_routing || _choice == null) return;
    final elapsed = DateTime.now().difference(_startedAt);
    if (elapsed < _minSplash) {
      await Future<void>.delayed(_minSplash - elapsed);
    }
    if (!mounted || _routing) return;
    _routing = true;
    SystemChrome.setPreferredOrientations(
      const <DeviceOrientation>[DeviceOrientation.portraitUp],
    );
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    await _open(_choice!);
  }

  Future<void> _open(RouteChoice choice) async {
    final warden = widget.warden;

    // Organic / gate disabled → hand off to the native game splash.
    if (choice is NativeChoice || warden == null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const SplashScreen()),
      );
      return;
    }

    if (choice is OfflineChoice) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => OfflinePane(
            pulse: warden.pulse,
            retryBuilder: (_) => IgnitionScreen(warden: warden),
          ),
        ),
      );
      return;
    }

    if (choice is PortalChoice) {
      Widget portalBuilder(BuildContext _) => PortalView(
            url: choice.url,
            coldLaunch: choice.coldLaunch,
            coffer: warden.coffer,
            pulse: warden.pulse,
            beacon: warden.beacon,
            agent: warden.agent,
          );

      if (warden.coffer.shouldShowPushInvite &&
          await warden.beacon.canOfferPermission()) {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => NotifPitch(
              coffer: warden.coffer,
              beacon: warden.beacon,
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
    final landscape = orientation == Orientation.landscape;
    final asset = landscape
        ? 'assets/Horizontal_Loading_Screen.webp'
        : 'assets/Vertical_Loading_Screen.webp';
    final screenW = MediaQuery.of(context).size.width;
    final barWidth = landscape ? screenW * 0.42 : screenW * 0.74;
    final barPadBottom = landscape ? 18.0 : 56.0;
    final clamped = _progress.clamp(0.0, 1.0);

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
                padding: EdgeInsets.only(bottom: barPadBottom),
                child: _IgnitionBar(progress: clamped, width: barWidth),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IgnitionBar extends StatelessWidget {
  const _IgnitionBar({required this.progress, required this.width});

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
                  tween: Tween<double>(begin: 0, end: progress),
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
