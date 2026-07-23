import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

/// Reads (and clears) the cold-start push destination that SceneDelegate wrote
/// into UserDefaults when the app was launched by tapping a notification while
/// killed. The key MUST stay in sync with SceneDelegate's `coldTapKey`
/// (`flutter.` prefix on the native side).
class ColdTapReader {
  static const String _dartKey = 'ccr_cold_tap';

  static Future<String?> consume() async {
    if (!Platform.isIOS) return null;
    try {
      final preferences = await SharedPreferences.getInstance();
      final value = preferences.getString(_dartKey)?.trim();
      if (value == null || value.isEmpty) return null;
      await preferences.remove(_dartKey);
      return value;
    } catch (_) {
      return null;
    }
  }
}
