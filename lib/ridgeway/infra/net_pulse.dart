import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Connectivity + reachability checks for the boot pipeline. Deliberately does
/// NOT probe our own backend (VPN + not-yet-propagated DNS would false-flag
/// offline); anchored to two independent, high-uptime public hosts.
class NetPulse {
  final Connectivity _conn = Connectivity();

  /// True if the OS reports any active network interface.
  Future<bool> hasInterface() async {
    try {
      final report = await _conn.checkConnectivity();
      for (final entry in report) {
        if (entry != ConnectivityResult.none) return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  static const List<String> _anchors = <String>[
    'www.microsoft.com',
    'www.wikipedia.org',
  ];

  /// Reliable reachability check. Each DNS lookup is time-boxed so Retry can
  /// never hang forever.
  Future<bool> canReachNetwork() async {
    if (!await hasInterface()) return false;
    for (final host in _anchors) {
      try {
        final result = await InternetAddress.lookup(
          host,
        ).timeout(const Duration(seconds: 3));
        for (final address in result) {
          if (address.rawAddress.isNotEmpty) return true;
        }
      } catch (_) {
        // Try the next anchor before declaring offline.
      }
    }
    return false;
  }

  Stream<List<ConnectivityResult>> get changes => _conn.onConnectivityChanged;
}
