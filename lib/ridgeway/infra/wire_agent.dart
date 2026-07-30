import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../config/ridge_config.dart';

/// HTTP client that composes a real Mobile Safari User-Agent (built from the
/// device's actual iOS version) and applies it to every outgoing request. The
/// same UA is reused by the WebView so the partner backend always sees one
/// consistent client.
///
/// GAME THEME CATEGORY: crash (no appid/appname suffix appended).
class WireAgent extends http.BaseClient {
  WireAgent();

  final http.Client _dispatch = http.Client();
  String? _agentLine;

  Future<void> prepare() async {
    try {
      if (!Platform.isIOS) {
        _agentLine = _defaultAgent();
        return;
      }
      final info = await DeviceInfoPlugin().iosInfo;
      _agentLine = _compose(_pinIosVersion(info.systemVersion));
    } catch (_) {
      _agentLine = _defaultAgent();
    }
  }

  String get userAgent => _agentLine ?? _defaultAgent();

  String _pinIosVersion(String raw) {
    final parts = <int>[];
    for (final chunk in raw.split('.')) {
      final v = int.tryParse(chunk);
      if (v != null) parts.add(v);
      if (parts.length == 3) break;
    }
    if (parts.isEmpty || parts.first < 18) return '18.6';
    return parts.join('.');
  }

  String _compose(String iosVersion) {
    final buffer = StringBuffer('Mozilla/5.0 (iPhone; CPU iPhone OS ');
    buffer.write(iosVersion.replaceAll('.', '_'));
    buffer.write(' like Mac OS X) AppleWebKit/');
    buffer.write(RidgeConfig.webKitVersion);
    buffer.write(' (KHTML, like Gecko) Version/');
    buffer.write(RidgeConfig.safariVersion);
    buffer.write(' Mobile/15E148 Safari/');
    buffer.write(RidgeConfig.safariTail);
    return buffer.toString();
  }

  String _defaultAgent() => _compose('18.6');

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => userAgent);
    return _dispatch.send(request);
  }

  @override
  void close() => _dispatch.close();
}
