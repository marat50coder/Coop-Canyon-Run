import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

/// Reads (and clears) the cold-start push destination that SceneDelegate wrote
/// into UserDefaults when the app was launched by tapping a notification while
/// killed. The [_dartKey] MUST stay in sync with SceneDelegate's `coldTapKey`
/// (`flutter.` prefix on the native side).
class FrostTap {
  static const String _dartKey = 'crun_launch_link';

  static Future<String?> consume() async {
    if (!Platform.isIOS) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_dartKey);
      final trimmed = raw?.trim();
      if (trimmed == null || trimmed.isEmpty) return null;
      await prefs.remove(_dartKey);
      return trimmed;
    } catch (_) {
      return null;
    }
  }
}
