import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Connectivity probe.
///
/// [isReachable] does a real DNS lookup on top of the adapter state so
/// captive portals / limited networks are treated as offline. VPN,
/// Bluetooth and "other" transports are whitelisted alongside Wi-Fi and
/// mobile because the connectivity plugin briefly reports "none" while
/// the VPN interface is being brought up, which would otherwise flicker
/// the offline screen for genuinely-online users.
class WireGauge {
  WireGauge({Connectivity? engine})
      : _engine = engine ?? Connectivity();

  final Connectivity _engine;

  static const Set<ConnectivityResult> _liveTransports = <ConnectivityResult>{
    ConnectivityResult.wifi,
    ConnectivityResult.mobile,
    ConnectivityResult.ethernet,
    ConnectivityResult.vpn,
    ConnectivityResult.bluetooth,
    ConnectivityResult.other,
  };

  Future<bool> isReachable() async {
    final List<ConnectivityResult> states =
        await _engine.checkConnectivity();
    if (!states.any(_liveTransports.contains)) return false;

    try {
      // 7-second timeout — real "no route" cases raise SocketException
      // instantly, so a longer cap is free but rescues slow-DNS VPN
      // tunnels from flapping into the offline screen.
      final List<InternetAddress> hits = await InternetAddress
          .lookup('cloudflare.com')
          .timeout(const Duration(seconds: 7));
      return hits.isNotEmpty && hits.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Stream<List<ConnectivityResult>> get updates =>
      _engine.onConnectivityChanged;
}
