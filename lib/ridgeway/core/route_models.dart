/// Persisted routing stamp for a given install. The string values written to
/// storage differ from any sibling app's — parsing is tolerant of the previous
/// spelling so an in-place upgrade never re-routes an existing user.
enum RouteStamp {
  /// Committed to the native game (organic / no offer).
  native,

  /// Committed to the WebView portal (attributed / has offer).
  webportal,

  /// Not decided yet (first launch, or offline first launch that never
  /// received a config response).
  pending;

  String get storageValue => switch (this) {
    RouteStamp.native => 'native',
    RouteStamp.webportal => 'webportal',
    RouteStamp.pending => 'pending',
  };

  static RouteStamp parse(String? value) {
    if (value == null) return RouteStamp.pending;
    switch (value) {
      case 'webportal':
      case 'remote':
      case 'portal':
      case 'web':
        return RouteStamp.webportal;
      case 'native':
      case 'local':
      case 'game':
        return RouteStamp.native;
      default:
        return RouteStamp.pending;
    }
  }
}

/// Parsed response from the config endpoint.
class PortalReply {
  const PortalReply({
    required this.accepted,
    this.url,
    this.expiresAt,
    this.reason,
  });

  factory PortalReply.fromJson(Map<String, dynamic> json) {
    final rawExpiry = json['expires'];
    return PortalReply(
      accepted: json['ok'] == true,
      url: json['url'] is String ? json['url'] as String : null,
      expiresAt: rawExpiry is num
          ? rawExpiry.toInt()
          : int.tryParse(rawExpiry?.toString() ?? ''),
      reason: json['message']?.toString(),
    );
  }

  factory PortalReply.rejected(String reason) =>
      PortalReply(accepted: false, reason: reason);

  final bool accepted;
  final String? url;
  final int? expiresAt;
  final String? reason;

  bool get hasDestination => accepted && (url?.isNotEmpty ?? false);
}

/// Where the boot pipeline decided to send the user.
sealed class RouteChoice {
  const RouteChoice();
}

/// Native game (white part).
final class NativeChoice extends RouteChoice {
  const NativeChoice();
}

/// WebView portal (gray part).
final class PortalChoice extends RouteChoice {
  const PortalChoice(this.url, {this.coldLaunch = false});

  final String url;
  final bool coldLaunch;
}

/// No connectivity — show the no-signal screen.
final class OfflineChoice extends RouteChoice {
  const OfflineChoice({required this.returnToNative});

  final bool returnToNative;
}
