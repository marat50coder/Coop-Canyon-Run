import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/splash_screen.dart';
import 'ui/theme.dart';

void main() {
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

  // Immersive full-screen and all orientations allowed for the splash.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  runApp(const CoopCanyonApp());
}

class CoopCanyonApp extends StatelessWidget {
  const CoopCanyonApp({super.key});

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
      home: const SplashScreen(),
    );
  }
}
