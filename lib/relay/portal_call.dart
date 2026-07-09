import 'dart:convert';

import '../reply/portal_reply.dart';
import '../setup/roost_setup.dart';
import 'plume_agent.dart';
import 'roost_safe.dart';

/// Sends the merged attribution body to the gate endpoint and translates
/// the response into a [PortalReply]. On success the resolved link + TTL
/// are cached so returning launches can fall back to them if the network
/// later fails. Any error path — missing endpoint, non-200 HTTP, JSON
/// parse failure, timeout — collapses to a `.miss()` reply that routes
/// the user to the native game.
class PortalCall {
  PortalCall(this._safe);

  final RoostSafe _safe;

  Future<PortalReply> query(Map<String, dynamic> body) async {
    final String endpoint = RoostSetup.gateEndpoint;
    if (endpoint.isEmpty) {
      return PortalReply.miss('endpoint-missing');
    }

    try {
      final dynamic response = await plumeAgent
          .post(
            Uri.parse(endpoint),
            headers: const <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        return PortalReply.miss('http-${response.statusCode}');
      }

      final Map<String, dynamic> map =
          jsonDecode(response.body) as Map<String, dynamic>;
      final PortalReply reply = PortalReply.fromMap(map);

      if (reply.pass && reply.hasDestination) {
        await _safe.writeCachedLink(reply.destination!);
        if (reply.expiresAt != null) {
          await _safe.writeLinkExpiresAt(reply.expiresAt!);
        }
      }
      return reply;
    } catch (e) {
      return PortalReply.miss(e.toString());
    }
  }

  Future<String?> cachedLink() => _safe.readCachedLink();
}
