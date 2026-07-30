import 'dart:async';
import 'dart:io';

import 'config/ridge_config.dart';
import 'core/route_models.dart';
import 'infra/attrib_sensor.dart';
import 'infra/frost_tap.dart';
import 'infra/gate_post.dart';
import 'infra/local_coffer.dart';
import 'infra/net_pulse.dart';
import 'infra/notif_beacon.dart';
import 'infra/wire_agent.dart';

/// The whole routing brain: cold-start push → first launch → returning-portal
/// → returning-native. Decides between the WebView portal (gray) and the
/// native game (white / organic).
class PathWarden {
  PathWarden({
    required this.coffer,
    required this.pulse,
    required this.sensor,
    required this.post,
    required this.beacon,
    required this.agent,
    required this.runtimeEnabled,
  });

  final LocalCoffer coffer;
  final NetPulse pulse;
  final AttribSensor sensor;
  final GatePost post;
  final NotifBeacon beacon;
  final WireAgent agent;
  final bool runtimeEnabled;

  bool get enabled => runtimeEnabled && RidgeConfig.grayCredentialsReady;

  Future<RouteChoice>? _pending;

  /// De-duplicates only *concurrent* calls (the launch screen can build twice
  /// at startup → avoids a double attribution / config POST). The cache clears
  /// once the pipeline finishes, so a later Retry from the offline screen runs
  /// the whole pipeline again instead of replaying a stale OfflineChoice.
  Future<RouteChoice> decide({
    required void Function(double value) onProgress,
  }) =>
      _pending ??= _decide(onProgress: onProgress)
          .whenComplete(() => _pending = null);

  Future<RouteChoice> _decide({
    required void Function(double value) onProgress,
  }) async {
    if (!enabled) {
      emberLog(
        () => '[CRUN.WARDEN] gate disabled runtime=$runtimeEnabled '
            'creds=${RidgeConfig.grayCredentialsReady}',
      );
      onProgress(1);
      return const NativeChoice();
    }

    emberLog(() => '[CRUN.WARDEN] decide start stamp=${coffer.stamp}');

    beacon.onTokenChanged = _refreshWithToken;

    // Cold-start push tap is consumed FIRST — before probe/attribution — so
    // the tapped URL is never lost to a timeout race.
    final coldUrl = await FrostTap.consume();
    if (coldUrl != null) {
      await coffer.saveStamp(RouteStamp.webportal);
      await coffer.consumePushUrl();
      unawaited(_backgroundDispatch());
      onProgress(1);
      return PortalChoice(coldUrl, coldLaunch: true);
    }

    onProgress(0.12);
    switch (coffer.stamp) {
      case RouteStamp.pending:
        return _firstDecision(onProgress);
      case RouteStamp.webportal:
        return _returningPortal(onProgress);
      case RouteStamp.native:
        return _returningNative(onProgress);
    }
  }

  Future<RouteChoice> _firstDecision(void Function(double) progress) async {
    if (!await pulse.hasInterface()) {
      emberLog(() => '[CRUN.WARDEN] first: no interface → offline');
      return const OfflineChoice(returnToNative: false);
    }
    progress(0.28);
    try {
      await beacon.boot();
    } catch (_) {}
    if (!await pulse.canReachNetwork()) {
      emberLog(() => '[CRUN.WARDEN] first: DNS probe failed → offline');
      return const OfflineChoice(returnToNative: false);
    }
    progress(0.48);
    await sensor.awaitSignals();
    progress(0.72);
    final reply = await _requestConfig();
    progress(1);
    emberLog(
      () => '[CRUN.WARDEN] first: hasDest=${reply.hasDestination} '
          'url=${reply.url}',
    );
    if (reply.hasDestination) {
      await coffer.saveStamp(RouteStamp.webportal);
      return PortalChoice(reply.url!);
    }
    // Only a successful response with no URL commits the game path.
    await coffer.saveStamp(RouteStamp.native);
    return const NativeChoice();
  }

  Future<RouteChoice> _returningPortal(void Function(double) progress) async {
    if (!await pulse.hasInterface()) {
      return const OfflineChoice(returnToNative: false);
    }
    final pushUrl = await coffer.consumePushUrl();
    if (pushUrl != null && pushUrl.isNotEmpty) {
      progress(1);
      return PortalChoice(pushUrl);
    }
    final cached = await coffer.savedUrl();
    if (cached != null && !coffer.cachedUrlExpired) {
      progress(1);
      return PortalChoice(cached);
    }

    await Future.wait<void>(<Future<void>>[beacon.boot(), sensor.start()]);
    if (!await pulse.canReachNetwork()) {
      return const OfflineChoice(returnToNative: false);
    }
    progress(0.62);
    await sensor.awaitSignals(installTimeout: const Duration(seconds: 5));
    final reply = await _requestConfig();
    progress(1);
    if (reply.hasDestination) return PortalChoice(reply.url!);
    if (cached != null) return PortalChoice(cached);
    return const OfflineChoice(returnToNative: false);
  }

  Future<RouteChoice> _returningNative(void Function(double) progress) async {
    if (!await pulse.hasInterface()) {
      progress(1);
      return const NativeChoice();
    }
    await Future.wait<void>(<Future<void>>[beacon.boot(), sensor.start()]);
    if (!await pulse.canReachNetwork()) {
      progress(1);
      return const NativeChoice();
    }
    progress(0.55);
    await sensor.awaitSignals();
    final reply = await _requestConfig();
    progress(1);
    if (!reply.hasDestination) return const NativeChoice();
    await coffer.saveStamp(RouteStamp.webportal);
    return PortalChoice(reply.url!);
  }

  Future<PortalReply> _requestConfig({String? token}) async {
    final body = await sensor.compose(
      locale: Platform.localeName.replaceAll('-', '_'),
      pushToken: token ?? beacon.token,
    );
    return post.request(body);
  }

  Future<void> _backgroundDispatch() async {
    try {
      await Future.wait<void>(<Future<void>>[
        beacon.boot(),
        sensor.awaitSignals(),
      ]);
      await _requestConfig();
    } catch (_) {}
  }

  Future<void> _refreshWithToken(String token) async {
    try {
      await _requestConfig(token: token);
    } catch (_) {}
  }
}
