import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

import 'local_coffer.dart';

@pragma('vm:entry-point')
Future<void> crunBackgroundMessage(RemoteMessage _) async {}

/// Firebase Cloud Messaging / APNs owner: boots messaging, waits for the APNs
/// token, extracts destination URLs from push payloads, and drives the push
/// permission request. Server contract for payload keys stays unchanged.
class NotifBeacon {
  NotifBeacon(this._coffer, {required this.enabled});

  final LocalCoffer _coffer;
  final bool enabled;
  FirebaseMessaging? _messaging;
  Future<void>? _bootFuture;
  Future<bool>? _permissionFuture;
  String? _token;

  void Function(String url)? onDestination;
  void Function(String token)? onTokenChanged;

  String? get token => _token;

  Future<void> boot() => _bootFuture ??= _boot();

  Future<void> _boot() async {
    if (!enabled) return;
    final messaging = FirebaseMessaging.instance;
    _messaging = messaging;

    final initial = await messaging.getInitialMessage().timeout(
      const Duration(seconds: 4),
      onTimeout: () => null,
    );
    final initialUrl = initial == null ? null : _pluckUrl(initial.data);
    if (initialUrl != null) await _coffer.stashPushUrl(initialUrl);

    FirebaseMessaging.onBackgroundMessage(crunBackgroundMessage);
    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    messaging.onTokenRefresh.listen((value) {
      _token = value;
      onTokenChanged?.call(value);
    });

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final url = _pluckUrl(message.data);
      if (url == null) return;
      final sink = onDestination;
      if (sink == null) {
        _coffer.stashPushUrl(url);
      } else {
        sink(url);
      }
    });

    await _waitForApns();
    _token = await messaging.getToken();
  }

  // Server contract — do NOT rename keys.
  static const List<String> _urlKeys = <String>[
    'deep_link',
    'target',
    'url',
    'deeplink',
    'link',
  ];
  static const List<String> _containerKeys = <String>['payload', 'data'];

  String? _pluckUrl(Map<String, dynamic> payload) {
    for (final key in _urlKeys) {
      final value = payload[key];
      if (value is String) {
        final trimmed = value.trim();
        if (trimmed.isNotEmpty) return trimmed;
      }
    }
    for (final key in _containerKeys) {
      final nested = payload[key];
      if (nested is Map) {
        final deeper = _pluckUrl(Map<String, dynamic>.from(nested));
        if (deeper != null) return deeper;
      }
    }
    return null;
  }

  Future<void> _waitForApns({int attempts = 6}) async {
    final messaging = _messaging;
    if (messaging == null) return;
    for (var i = 0; i < attempts; i++) {
      try {
        final token = await messaging.getAPNSToken();
        if (token != null && token.isNotEmpty) return;
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 550));
    }
  }

  Future<bool> canOfferPermission() async {
    if (!enabled || _coffer.pushDeniedByOs) return false;
    final messaging = _messaging;
    if (messaging == null) return false;
    final settings = await messaging.getNotificationSettings();
    final status = settings.authorizationStatus;
    if (status == AuthorizationStatus.denied) {
      await _coffer.markPushDeniedByOs();
      return false;
    }
    return status == AuthorizationStatus.notDetermined ||
        status == AuthorizationStatus.provisional;
  }

  Future<bool> askPermission() {
    return _permissionFuture ??= _runPermissionRequest().whenComplete(
      () => _permissionFuture = null,
    );
  }

  Future<bool> _runPermissionRequest() async {
    final messaging = _messaging;
    if (!enabled || messaging == null) return false;
    final result = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    final accepted =
        result.authorizationStatus == AuthorizationStatus.authorized ||
        result.authorizationStatus == AuthorizationStatus.provisional;
    await _coffer.setPushAllowed(accepted);
    if (!accepted && result.authorizationStatus == AuthorizationStatus.denied) {
      await _coffer.markPushDeniedByOs();
    }
    if (accepted) {
      await _waitForApns(attempts: 14);
      _token = await messaging.getToken();
      final refreshed = _token;
      if (refreshed != null && refreshed.isNotEmpty) {
        onTokenChanged?.call(refreshed);
      }
    }
    return accepted;
  }
}
