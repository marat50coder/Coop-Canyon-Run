import 'dart:async';
import 'dart:io';

import 'config/canyon_config.dart';
import 'core/run_models.dart';
import 'infra/cold_tap_reader.dart';
import 'infra/device_agent.dart';
import 'infra/gate_exchange.dart';
import 'infra/link_probe.dart';
import 'infra/push_relay.dart';
import 'infra/run_vault.dart';
import 'infra/track_signal.dart';

/// The whole routing brain: cold-start push → first launch → returning-remote
/// → returning-local. Decides between the WebView portal (gray) and the native
/// game (white/organic).
class RunGate {
  RunGate({
    required this.vault,
    required this.probe,
    required this.track,
    required this.exchange,
    required this.push,
    required this.agent,
    required this.runtimeEnabled,
  });

  final RunVault vault;
  final LinkProbe probe;
  final TrackSignal track;
  final GateExchange exchange;
  final PushRelay push;
  final DeviceAgent agent;
  final bool runtimeEnabled;

  bool get enabled => runtimeEnabled && CanyonConfig.grayCredentialsReady;

  Future<TrailTarget>? _decideFuture;

  /// De-duplicates only *concurrent* calls (the launch screen can build twice
  /// at startup → avoids a double attribution / config POST). The cache clears
  /// once the pipeline finishes, so a later Retry from the offline screen runs
  /// the whole pipeline again instead of replaying a stale OfflineTarget.
  Future<TrailTarget> decide({
    required void Function(double value) onProgress,
  }) =>
      _decideFuture ??= _decide(onProgress: onProgress)
          .whenComplete(() => _decideFuture = null);

  Future<TrailTarget> _decide({
    required void Function(double value) onProgress,
  }) async {
    if (!enabled) {
      trailTrace(
        () => '[CCR.GATE] gate disabled runtime=$runtimeEnabled '
            'creds=${CanyonConfig.grayCredentialsReady}',
      );
      onProgress(1);
      return const LocalTarget();
    }

    trailTrace(() => '[CCR.GATE] decide start stage=${vault.stage}');

    push.onTokenChanged = _refreshForToken;

    // Cold-start push tap is consumed FIRST — before probe/attribution — so
    // the tapped URL is never lost to a timeout race.
    final coldUrl = await ColdTapReader.consume();
    if (coldUrl != null) {
      await vault.saveStage(TrailStage.remote);
      await vault.consumePushUrl();
      unawaited(_backgroundDispatch());
      onProgress(1);
      return RemoteTarget(coldUrl, coldLaunch: true);
    }

    onProgress(0.12);
    return switch (vault.stage) {
      TrailStage.unknown => _firstDecision(onProgress),
      TrailStage.remote => _returningRemote(onProgress),
      TrailStage.local => _returningLocal(onProgress),
    };
  }

  Future<TrailTarget> _firstDecision(void Function(double) progress) async {
    if (!await probe.hasInterface()) {
      trailTrace(() => '[CCR.GATE] first: no interface → offline');
      return const OfflineTarget(returnToLocal: false);
    }
    progress(0.28);
    try {
      await push.boot();
    } catch (_) {}
    if (!await probe.canReachNetwork()) {
      trailTrace(() => '[CCR.GATE] first: DNS probe failed → offline');
      return const OfflineTarget(returnToLocal: false);
    }
    progress(0.48);
    await track.awaitSignals();
    progress(0.72);
    final reply = await _requestConfig();
    progress(1);
    trailTrace(
      () => '[CCR.GATE] first: hasDest=${reply.hasDestination} url=${reply.url}',
    );
    if (reply.hasDestination) {
      await vault.saveStage(TrailStage.remote);
      return RemoteTarget(reply.url!);
    }
    // Only a successful response with no URL commits the game path.
    await vault.saveStage(TrailStage.local);
    return const LocalTarget();
  }

  Future<TrailTarget> _returningRemote(void Function(double) progress) async {
    if (!await probe.hasInterface()) {
      return const OfflineTarget(returnToLocal: false);
    }
    final pending = await vault.consumePushUrl();
    if (pending != null && pending.isNotEmpty) {
      progress(1);
      return RemoteTarget(pending);
    }
    final cached = await vault.savedUrl();
    if (cached != null && !vault.cachedUrlExpired) {
      progress(1);
      return RemoteTarget(cached);
    }

    await Future.wait<void>(<Future<void>>[
      push.boot(),
      track.start(),
    ]);
    if (!await probe.canReachNetwork()) {
      return const OfflineTarget(returnToLocal: false);
    }
    progress(0.62);
    await track.awaitSignals(installTimeout: const Duration(seconds: 5));
    final reply = await _requestConfig();
    progress(1);
    if (reply.hasDestination) return RemoteTarget(reply.url!);
    if (cached != null) return RemoteTarget(cached);
    return const OfflineTarget(returnToLocal: false);
  }

  Future<TrailTarget> _returningLocal(void Function(double) progress) async {
    if (!await probe.hasInterface()) {
      progress(1);
      return const LocalTarget();
    }
    await Future.wait<void>(<Future<void>>[
      push.boot(),
      track.start(),
    ]);
    if (!await probe.canReachNetwork()) {
      progress(1);
      return const LocalTarget();
    }
    progress(0.55);
    await track.awaitSignals();
    final reply = await _requestConfig();
    progress(1);
    if (!reply.hasDestination) return const LocalTarget();
    await vault.saveStage(TrailStage.remote);
    return RemoteTarget(reply.url!);
  }

  Future<GateReply> _requestConfig({String? token}) async {
    final body = await track.compose(
      locale: Platform.localeName.replaceAll('-', '_'),
      pushToken: token ?? push.token,
    );
    return exchange.request(body);
  }

  Future<void> _backgroundDispatch() async {
    try {
      await Future.wait<void>(<Future<void>>[
        push.boot(),
        track.awaitSignals(),
      ]);
      await _requestConfig();
    } catch (_) {}
  }

  Future<void> _refreshForToken(String token) async {
    try {
      await _requestConfig(token: token);
    } catch (_) {}
  }
}
