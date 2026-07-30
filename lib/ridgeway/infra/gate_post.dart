import 'dart:convert';

import '../config/ridge_config.dart';
import '../core/route_models.dart';
import 'attrib_sensor.dart';
import 'local_coffer.dart';
import 'wire_agent.dart';

/// Posts the composed body to the config endpoint and parses the reply. On a
/// successful reply that carries a URL, the URL + expiry are cached in the
/// coffer so returning-remote sessions can skip the network round-trip.
class GatePost {
  GatePost(this._agent, this._coffer);

  final WireAgent _agent;
  final LocalCoffer _coffer;

  Future<PortalReply> request(Map<String, dynamic> payload) async {
    if (!RidgeConfig.grayCredentialsReady) {
      return PortalReply.rejected('credentials_unavailable');
    }
    try {
      emberLog(() => '[CRUN.POST] request ${jsonEncode(payload)}');
      final response = await _agent
          .post(
            Uri.parse(RidgeConfig.endpoint),
            headers: const <String, String>{
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));
      emberLog(
        () => '[CRUN.POST] response ${response.statusCode} ${response.body}',
      );
      if (response.statusCode != 200) {
        return PortalReply.rejected('http_${response.statusCode}');
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return PortalReply.rejected('invalid_response');
      final reply = PortalReply.fromJson(Map<String, dynamic>.from(decoded));
      if (reply.hasDestination) {
        await _coffer.cacheUrl(reply.url!, reply.expiresAt);
      }
      return reply;
    } catch (error) {
      emberLog(() => '[CRUN.POST] failed: $error');
      return PortalReply.rejected('network_failure');
    }
  }
}
