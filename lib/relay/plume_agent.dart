import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../setup/sealed_keys.dart';

// HTTP client wearing a forged Chrome-on-Android user-agent.
//
// Both the config POST and the WebView share this UA so the partner
// backend sees a consistent identity across both channels.
// Chrome/WebKit version fragments come from the sealed key table and
// never appear as plaintext in the compiled binary.
//
// GAME THEME CATEGORY: slot  (appid/appname suffix REQUIRED)
// Roost Run is a slot-themed game. The partner backend requires the
// identity suffix `appid/<bundleId> appname/<AppName>` appended to the
// end of every UA string.
// See .cursor/rules/gray_user_agent.mdc §2 for the decision rules.
const String _kUaSuffix = 'appid/com.chicken.roostrun appname/RoostRun';

class PlumeAgent extends http.BaseClient {
  final http.Client _delegate = http.Client();
  String _agent = 'Mozilla/5.0';

  String get agent => _agent;

  /// Reads device info + revealed version fragments and assembles the UA.
  /// Call once from main() before any HTTP request goes out.
  Future<void> warm() async {
    final String chrome = _orFallback(revealChromeVersion(), '149.0.0.0');
    final String webkit = _orFallback(revealWebkitVersion(), '537.36');

    try {
      final DeviceInfoPlugin probe = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final AndroidDeviceInfo a = await probe.androidInfo;
        final String build = a.display.isNotEmpty ? a.display : a.id;
        _agent = 'Mozilla/5.0 (Linux; Android ${a.version.release}; '
            '${a.brand} ${a.model} Build/$build) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Chrome/$chrome Mobile Safari/$webkit '
            '$_kUaSuffix';
      } else if (Platform.isIOS) {
        final IosDeviceInfo i = await probe.iosInfo;
        final String os = i.systemVersion.replaceAll('.', '_');
        _agent = 'Mozilla/5.0 (iPhone; CPU iPhone OS $os like Mac OS X) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Version/${i.systemVersion} Mobile/15E148 Safari/$webkit '
            '$_kUaSuffix';
      }
    } catch (_) {
      _agent = 'Mozilla/5.0 (Linux; Android 14; Pixel 8 Build/UQ1A) '
          'AppleWebKit/$webkit (KHTML, like Gecko) '
          'Chrome/$chrome Mobile Safari/$webkit '
          '$_kUaSuffix';
    }
  }

  static String _orFallback(String value, String fallback) =>
      value.isNotEmpty ? value : fallback;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => _agent);
    return _delegate.send(request);
  }

  @override
  void close() => _delegate.close();
}

/// Process-wide HTTP client used by every gray-flow bridge.
final PlumeAgent plumeAgent = PlumeAgent();
