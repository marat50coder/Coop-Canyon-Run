import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../config/ridge_config.dart';
import 'wire_agent.dart';

/// Debug-only trace (stripped from release builds via the assert wrapper, so
/// none of the log strings ship in the release binary).
void emberLog(String Function() build) {
  assert(() {
    debugPrint(build());
    return true;
  }());
}

/// AppsFlyer attribution: warms up the SDK, awaits conversion + deep-link
/// signals, drives the ATT prompt, and composes the flat config-endpoint body.
class AttribSensor {
  AttribSensor(this._agent);

  final WireAgent _agent;
  AppsflyerSdk? _sdk;
  Map<String, dynamic>? _install;
  Map<String, dynamic>? _reopen;
  Map<String, dynamic>? _deepLink;
  Future<void>? _bootFuture;
  final Completer<void> _installReady = Completer<void>();
  final Completer<void> _deepLinkReady = Completer<void>();

  Future<void> start() => _bootFuture ??= _start();

  Future<void> _start() async {
    if (!RidgeConfig.grayCredentialsReady) {
      _resolveEmpty();
      return;
    }
    try {
      await _driveAttPromptIfNeeded();
      final sdk = AppsflyerSdk(
        AppsFlyerOptions(
          afDevKey: RidgeConfig.appsFlyerKey,
          appId: RidgeConfig.iosStoreId,
          showDebug: kDebugMode,
          timeToWaitForATTUserAuthorization: 4,
        ),
      );
      _sdk = sdk;
      sdk.onInstallConversionData(_absorbInstall);
      sdk.onAppOpenAttribution((raw) => _reopen = _flatten(raw));
      sdk.onDeepLinking((result) {
        final event = result.deepLink?.clickEvent;
        if (event != null) _deepLink = Map<String, dynamic>.from(event);
        if (!_deepLinkReady.isCompleted) _deepLinkReady.complete();
      });
      await sdk.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (error) {
      emberLog(() => '[CRUN.SENSOR] init failed: $error');
      _resolveEmpty();
    }
  }

  Future<void> _driveAttPromptIfNeeded() async {
    if (!Platform.isIOS) return;
    final current = await AppTrackingTransparency.trackingAuthorizationStatus;
    if (current != TrackingStatus.notDetermined) return;
    // ATT must be requested after the first frame or iOS silently drops it.
    await WidgetsBinding.instance.endOfFrame;
    await Future<void>.delayed(const Duration(milliseconds: 320));
    await AppTrackingTransparency.requestTrackingAuthorization();
  }

  Future<void> _absorbInstall(dynamic raw) async {
    try {
      final map = _flatten(raw);
      final status = map['status']?.toString().toLowerCase();
      // AppsFlyer delivers {status:failure,...} when it can't reach its
      // servers (e.g. an ad-blocking VPN blackholes the SDK host). Never merge
      // that error map into the payload.
      final failed = status == 'failure' ||
          (map['af_status'] == null && map.containsKey('status'));
      emberLog(
        () => '[CRUN.SENSOR] conversion status=$status '
            'af_status=${map['af_status']} keys=${map.keys.toList()}',
      );
      if (failed) {
        _install = <String, dynamic>{};
      } else if (map['af_status'] == 'Organic') {
        // Organic false-positive: re-query GCD after a short wait.
        await Future<void>.delayed(
          const Duration(seconds: RidgeConfig.organicRecheckSeconds),
        );
        _install = await _fetchGcd() ?? map;
      } else {
        _install = map;
      }
    } catch (error) {
      emberLog(() => '[CRUN.SENSOR] conversion parse error: $error');
      _install = <String, dynamic>{};
    } finally {
      if (!_installReady.isCompleted) _installReady.complete();
    }
  }

  Map<String, dynamic> _flatten(dynamic raw) {
    if (raw is! Map) return <String, dynamic>{};
    final map = Map<String, dynamic>.from(raw);
    final payload = map['payload'];
    if (payload is Map) return Map<String, dynamic>.from(payload);
    return map;
  }

  Future<Map<String, dynamic>?> _fetchGcd() async {
    final uid = await appsFlyerId();
    if (uid == null || uid.isEmpty) return null;
    try {
      // iOS GCD uses the numeric App Store id, not the bundle id.
      final base = RidgeConfig.gcdBase;
      final glue = base.contains('?') ? '&' : '?';
      final uri = Uri.parse(
        '$base${glue}app_id=${RidgeConfig.iosStoreId}&device_id=$uid',
      );
      final response = await _agent
          .get(
            uri,
            headers: <String, String>{
              'Authorization': 'Bearer ${RidgeConfig.appsFlyerKey}',
            },
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> awaitSignals({
    Duration installTimeout = const Duration(seconds: 8),
  }) async {
    await start();
    await Future.wait<void>(<Future<void>>[
      _installReady.future.timeout(installTimeout, onTimeout: () {}),
      _deepLinkReady.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () {},
      ),
    ]);
  }

  Future<String?> appsFlyerId() async {
    try {
      return await _sdk?.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> compose({
    required String locale,
    String? pushToken,
  }) async {
    final body = <String, dynamic>{};
    if (_install != null) body.addAll(_install!);
    _copyIfAbsent(body, _reopen);
    _copyIfAbsent(body, _deepLink);

    body['af_id'] = await appsFlyerId() ?? body['af_id'] ?? '';
    body['bundle_id'] = RidgeConfig.bundleId;
    body['os'] = 'iOS';
    body['store_id'] = RidgeConfig.storeToken;
    body['locale'] = locale;
    if (pushToken != null &&
        pushToken.isNotEmpty &&
        RidgeConfig.firebaseProjectNumber.isNotEmpty) {
      body['push_token'] = pushToken;
      body['firebase_project_id'] = RidgeConfig.firebaseProjectNumber;
    }

    if (Platform.isIOS) {
      try {
        final att = await AppTrackingTransparency.trackingAuthorizationStatus;
        if (att == TrackingStatus.authorized) {
          final idfa = await AppTrackingTransparency.getAdvertisingIdentifier();
          if (idfa.isNotEmpty && !idfa.startsWith('00000000-')) {
            body['sub_id_10'] = idfa;
          }
        }
      } catch (_) {}
    }
    emberLog(() => '[CRUN.SENSOR] payload ${jsonEncode(body)}');
    return body;
  }

  void _copyIfAbsent(Map<String, dynamic> dst, Map<String, dynamic>? src) {
    if (src == null) return;
    for (final entry in src.entries) {
      dst.putIfAbsent(entry.key, () => entry.value);
    }
  }

  void _resolveEmpty() {
    if (!_installReady.isCompleted) _installReady.complete();
    if (!_deepLinkReady.isCompleted) _deepLinkReady.complete();
  }
}
