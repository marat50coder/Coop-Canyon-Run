import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'trailway/config/canyon_config.dart';
import 'trailway/infra/device_agent.dart';
import 'trailway/infra/gate_exchange.dart';
import 'trailway/infra/link_probe.dart';
import 'trailway/infra/push_relay.dart';
import 'trailway/infra/run_vault.dart';
import 'trailway/infra/track_signal.dart';
import 'trailway/pages/run_launch_screen.dart';
import 'trailway/run_gate.dart';
import 'ui/theme.dart';

/// Entrypoint. Warms up the gray-flow services, initialises Firebase (guarded)
/// and mounts the launch screen, which routes organic users to the game and
/// attributed users to the WebView portal. The white-part game initialises its
/// own storage/audio/assets inside its [SplashScreen] on the organic path.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Keep a friendly, non-crashing UI even if a widget throws in release.
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Container(
      color: AppColors.sky,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Text(
        'Oops! Something went wrong.\nPlease try again.',
        textAlign: TextAlign.center,
        style: AppText.title(20),
      ),
    );
  };

  final vault = RunVault();
  final agent = DeviceAgent();
  await Future.wait<void>(<Future<void>>[
    vault.initialize(),
    agent.prepare(),
  ]);

  assert(() {
    debugPrint(
      '[CCR.BOOT] credentialsReady=${CanyonConfig.grayCredentialsReady} '
      'endpoint=${CanyonConfig.endpoint} '
      'afKeyLen=${CanyonConfig.appsFlyerKey.length} '
      'fbNum=${CanyonConfig.firebaseProjectNumber}',
    );
    return true;
  }());

  var productionServicesReady = false;
  if (CanyonConfig.grayCredentialsReady) {
    try {
      await Firebase.initializeApp();
      productionServicesReady = true;
    } catch (error) {
      assert(() {
        debugPrint('[CCR.BOOT] Firebase.initializeApp failed: $error');
        return true;
      }());
    }
    if (productionServicesReady) {
      try {
        await FirebaseAppCheck.instance.activate(
          providerApple: kDebugMode
              ? const AppleDebugProvider()
              : const AppleAppAttestWithDeviceCheckFallbackProvider(),
        );
      } catch (error) {
        // App Check must never block FCM / gray routing.
        assert(() {
          debugPrint('[CCR.BOOT] AppCheck skipped: $error');
          return true;
        }());
      }
    }
  }

  final probe = LinkProbe();
  // Attribution + config POST must run even if Firebase failed to init;
  // only push/FCM needs productionServicesReady.
  final push = PushRelay(vault, enabled: productionServicesReady);
  final track = TrackSignal(agent);
  final gate = RunGate(
    vault: vault,
    probe: probe,
    track: track,
    exchange: GateExchange(agent, vault),
    push: push,
    agent: agent,
    runtimeEnabled: CanyonConfig.grayCredentialsReady,
  );

  // Immersive full-screen; all orientations allowed for the launch screen.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  runApp(CoopCanyonApp(gate: gate));
}

class CoopCanyonApp extends StatelessWidget {
  const CoopCanyonApp({super.key, this.gate});

  final RunGate? gate;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Coop Canyon Run',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: AppColors.grass,
        scaffoldBackgroundColor: AppColors.sky,
        fontFamily: 'Roboto',
      ),
      home: RunLaunchScreen(gate: gate),
    );
  }
}
