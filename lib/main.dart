import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ridgeway/config/ridge_config.dart';
import 'ridgeway/infra/attrib_sensor.dart';
import 'ridgeway/infra/gate_post.dart';
import 'ridgeway/infra/local_coffer.dart';
import 'ridgeway/infra/net_pulse.dart';
import 'ridgeway/infra/notif_beacon.dart';
import 'ridgeway/infra/wire_agent.dart';
import 'ridgeway/pages/ignition_screen.dart';
import 'ridgeway/path_warden.dart';
import 'ui/theme.dart';

/// Entrypoint. Warms up the gray-flow services, initialises Firebase (guarded)
/// and mounts the ignition screen, which routes organic users to the game and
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

  final coffer = LocalCoffer();
  final agent = WireAgent();
  await Future.wait<void>(<Future<void>>[
    coffer.initialize(),
    agent.prepare(),
  ]);

  assert(() {
    debugPrint(
      '[CRUN.BOOT] credentialsReady=${RidgeConfig.grayCredentialsReady} '
      'endpoint=${RidgeConfig.endpoint} '
      'afKeyLen=${RidgeConfig.appsFlyerKey.length} '
      'fbNum=${RidgeConfig.firebaseProjectNumber}',
    );
    return true;
  }());

  var productionServicesReady = false;
  if (RidgeConfig.grayCredentialsReady) {
    try {
      await Firebase.initializeApp();
      productionServicesReady = true;
    } catch (error) {
      assert(() {
        debugPrint('[CRUN.BOOT] Firebase.initializeApp failed: $error');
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
          debugPrint('[CRUN.BOOT] AppCheck skipped: $error');
          return true;
        }());
      }
    }
  }

  final pulse = NetPulse();
  // Attribution + config POST must run even if Firebase failed to init;
  // only push/FCM needs productionServicesReady.
  final beacon = NotifBeacon(coffer, enabled: productionServicesReady);
  final sensor = AttribSensor(agent);
  final warden = PathWarden(
    coffer: coffer,
    pulse: pulse,
    sensor: sensor,
    post: GatePost(agent, coffer),
    beacon: beacon,
    agent: agent,
    runtimeEnabled: RidgeConfig.grayCredentialsReady,
  );

  // Immersive full-screen; all orientations allowed for the launch screen.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  runApp(CoopCanyonApp(warden: warden));
}

class CoopCanyonApp extends StatelessWidget {
  const CoopCanyonApp({super.key, this.warden});

  final PathWarden? warden;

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
      home: IgnitionScreen(warden: warden),
    );
  }
}
