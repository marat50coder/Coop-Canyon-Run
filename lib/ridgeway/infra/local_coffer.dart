import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/route_models.dart';

/// Persistent session state: routing stamp, cached offer URL + expiry, pending
/// push URL, and push-invite bookkeeping. SharedPreferences hold non-sensitive
/// flags; secure storage holds the offer/push URLs.
class LocalCoffer {
  // New key prefix — completely different from any sibling app.
  static const String _stampKey = 'crun.ridge.stamp';
  static const String _expiryKey = 'crun.ridge.expiry';
  static const String _snoozeKey = 'crun.ridge.push.snooze';
  static const String _grantedKey = 'crun.ridge.push.granted';
  static const String _osDeniedKey = 'crun.ridge.push.osdenied';
  static const String _destKey = 'crun.ridge.secure.dest';
  static const String _pendingKey = 'crun.ridge.secure.pending';

  // Legacy key preserved for a one-shot in-place migration from the previous
  // build. Read-only; never written again.
  static const String _legacyStampKey = 'ccr.trail.stage';

  final FlutterSecureStorage _secure = const FlutterSecureStorage();
  late SharedPreferences _prefs;

  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
    await _migrateLegacyStampOnce();
  }

  Future<void> _migrateLegacyStampOnce() async {
    if (_prefs.containsKey(_stampKey)) return;
    final legacy = _prefs.getString(_legacyStampKey);
    if (legacy == null) return;
    await _prefs.setString(
      _stampKey,
      RouteStamp.parse(legacy).storageValue,
    );
    await _prefs.remove(_legacyStampKey);
  }

  RouteStamp get stamp => RouteStamp.parse(_prefs.getString(_stampKey));

  Future<void> saveStamp(RouteStamp value) =>
      _prefs.setString(_stampKey, value.storageValue);

  Future<String?> savedUrl() async {
    try {
      return await _secure.read(key: _destKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> cacheUrl(String url, int? expiresAt) async {
    try {
      await _secure.write(key: _destKey, value: url);
      if (expiresAt != null) {
        await _prefs.setInt(_expiryKey, expiresAt);
      }
    } catch (_) {}
  }

  bool get cachedUrlExpired {
    final expiry = _prefs.getInt(_expiryKey);
    if (expiry == null) return true;
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return nowSec >= expiry;
  }

  Future<void> stashPushUrl(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    try {
      await _secure.write(key: _pendingKey, value: trimmed);
    } catch (_) {}
  }

  Future<String?> consumePushUrl() async {
    try {
      final value = await _secure.read(key: _pendingKey);
      if (value != null) await _secure.delete(key: _pendingKey);
      return value;
    } catch (_) {
      return null;
    }
  }

  bool get pushAllowed => _prefs.getBool(_grantedKey) ?? false;
  bool get pushDeniedByOs => _prefs.getBool(_osDeniedKey) ?? false;

  Future<void> setPushAllowed(bool value) =>
      _prefs.setBool(_grantedKey, value);

  Future<void> markPushDeniedByOs() =>
      _prefs.setBool(_osDeniedKey, true);

  bool get shouldShowPushInvite {
    if (pushAllowed || pushDeniedByOs) return false;
    final until = _prefs.getInt(_snoozeKey);
    if (until == null) return true;
    return DateTime.now().millisecondsSinceEpoch ~/ 1000 >= until;
  }

  Future<void> snoozePushInvite(int epochSeconds) =>
      _prefs.setInt(_snoozeKey, epochSeconds);
}
