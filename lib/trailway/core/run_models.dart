/// Persisted routing stage for a given install.
enum TrailStage {
  /// Committed to the native game (organic / no offer).
  local,

  /// Committed to the WebView portal (attributed / has offer).
  remote,

  /// Not decided yet (first launch, or an offline first launch that never
  /// received a config response).
  unknown;

  String get storageValue => switch (this) {
    TrailStage.local => 'local',
    TrailStage.remote => 'remote',
    TrailStage.unknown => 'unknown',
  };

  static TrailStage parse(String? value) => switch (value) {
    // Accept legacy spellings so an in-place upgrade never re-routes a user.
    'remote' || 'portal' || 'web' => TrailStage.remote,
    'local' || 'native' || 'game' => TrailStage.local,
    _ => TrailStage.unknown,
  };
}

/// Parsed response from the config endpoint.
class GateReply {
  const GateReply({
    required this.accepted,
    this.url,
    this.expiresAt,
    this.reason,
  });

  factory GateReply.fromJson(Map<String, dynamic> json) {
    final rawExpiry = json['expires'];
    return GateReply(
      accepted: json['ok'] == true,
      url: json['url'] is String ? json['url'] as String : null,
      expiresAt: rawExpiry is num
          ? rawExpiry.toInt()
          : int.tryParse(rawExpiry?.toString() ?? ''),
      reason: json['message']?.toString(),
    );
  }

  factory GateReply.rejected(String reason) =>
      GateReply(accepted: false, reason: reason);

  final bool accepted;
  final String? url;
  final int? expiresAt;
  final String? reason;

  bool get hasDestination => accepted && (url?.isNotEmpty ?? false);
}

/// Where the boot pipeline decided to send the user.
sealed class TrailTarget {
  const TrailTarget();
}

/// Native game (white part).
final class LocalTarget extends TrailTarget {
  const LocalTarget();
}

/// WebView portal (gray part).
final class RemoteTarget extends TrailTarget {
  const RemoteTarget(this.url, {this.coldLaunch = false});

  final String url;
  final bool coldLaunch;
}

/// No connectivity — show the no-signal screen.
final class OfflineTarget extends TrailTarget {
  const OfflineTarget({required this.returnToLocal});

  final bool returnToLocal;
}
