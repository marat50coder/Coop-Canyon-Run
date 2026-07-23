import 'dart:convert';

import '../config/canyon_config.dart';
import '../core/run_models.dart';
import 'device_agent.dart';
import 'run_vault.dart';
import 'track_signal.dart';

/// Posts the composed body to the config endpoint and parses the reply. On a
/// successful reply with a URL, the URL + expiry are cached in the vault.
class GateExchange {
  GateExchange(this._agent, this._vault);

  final DeviceAgent _agent;
  final RunVault _vault;

  Future<GateReply> request(Map<String, dynamic> payload) async {
    if (!CanyonConfig.grayCredentialsReady) {
      return GateReply.rejected('credentials_unavailable');
    }
    try {
      trailTrace(() => '[CCR.EXCHANGE] request ${jsonEncode(payload)}');
      final response = await _agent
          .post(
            Uri.parse(CanyonConfig.endpoint),
            headers: const <String, String>{
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));
      trailTrace(
        () => '[CCR.EXCHANGE] response ${response.statusCode} ${response.body}',
      );
      if (response.statusCode != 200) {
        return GateReply.rejected('http_${response.statusCode}');
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return GateReply.rejected('invalid_response');
      final reply = GateReply.fromJson(Map<String, dynamic>.from(decoded));
      if (reply.hasDestination) {
        await _vault.cacheUrl(reply.url!, reply.expiresAt);
      }
      return reply;
    } catch (error) {
      trailTrace(() => '[CCR.EXCHANGE] failed: $error');
      return GateReply.rejected('network_failure');
    }
  }
}
