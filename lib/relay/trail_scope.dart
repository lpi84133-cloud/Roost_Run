import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../setup/roost_setup.dart';
import '../setup/sealed_keys.dart';
import 'plume_agent.dart';

/// Attribution collector.
///
/// Wires the AppsFlyer install-conversion callback, deep-link callback
/// and app-open callback, then folds them together into the JSON body
/// that goes to the gate endpoint. If the first callback comes back with
/// `af_status: Organic`, we suspect a false-positive (a real known SDK
/// bug for paid installs) and re-query the GCD endpoint after a short
/// delay. Absent a dev key the whole bridge short-circuits so the shell
/// does not stall for 30 seconds waiting for callbacks that will never
/// fire.
class TrailScope {
  AppsflyerSdk? _sdk;

  Map<String, dynamic>? _installData;
  Map<String, dynamic>? _deepLinkData;
  Map<String, dynamic>? _openData;

  final Completer<Map<String, dynamic>> _installReady =
      Completer<Map<String, dynamic>>();
  final Completer<void> _deepLinkReady = Completer<void>();

  bool _ignited = false;

  Future<void> spark() async {
    if (_ignited) return;
    _ignited = true;

    final String devKey = RoostSetup.attributionKey;
    if (devKey.isEmpty) {
      _resolveInstall(<String, dynamic>{});
      _resolveDeepLink();
      return;
    }

    final AppsFlyerOptions options = AppsFlyerOptions(
      afDevKey: devKey,
      appId: RoostSetup.appStoreNumericId,
      showDebug: kDebugMode,
      timeToWaitForATTUserAuthorization: 10,
    );

    final AppsflyerSdk sdk = AppsflyerSdk(options);
    _sdk = sdk;

    sdk.onInstallConversionData((dynamic raw) async {
      final Map<String, dynamic> payload = _flatten(raw);
      final String? status = payload['af_status']?.toString();
      if (status == 'Organic') {
        await Future<void>.delayed(
          Duration(seconds: RoostSetup.organicRetryDelaySeconds),
        );
        final Map<String, dynamic>? refreshed = await _gcdRetry();
        _installData = refreshed ?? payload;
      } else {
        _installData = payload;
      }
      _resolveInstall(_installData ?? <String, dynamic>{});
    });

    sdk.onAppOpenAttribution((dynamic raw) {
      _openData = _flatten(raw);
    });

    sdk.onDeepLinking((DeepLinkResult result) {
      final Map<String, dynamic>? click = result.deepLink?.clickEvent;
      if (click != null) {
        _deepLinkData = Map<String, dynamic>.from(click);
      }
      _resolveDeepLink();
    });

    try {
      await sdk.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (_) {
      _resolveInstall(<String, dynamic>{});
      _resolveDeepLink();
    }
  }

  Future<Map<String, dynamic>> waitForInstall({int seconds = 30}) {
    return _installReady.future.timeout(
      Duration(seconds: seconds),
      onTimeout: () => <String, dynamic>{},
    );
  }

  Future<void> waitForDeepLink() {
    return _deepLinkReady.future
        .timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  Future<String?> deviceUid() async {
    if (_sdk == null) return null;
    try {
      return await _sdk!.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  /// Merges install / deep-link / app-open payloads with the mandatory
  /// device-side fields and returns the JSON body the gate expects.
  Future<Map<String, dynamic>> composeGateBody({
    required String locale,
    String? pushToken,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};

    if (_installData != null) body.addAll(_installData!);
    _deepLinkData?.forEach((String k, dynamic v) => body.putIfAbsent(k, () => v));
    _openData?.forEach((String k, dynamic v) => body.putIfAbsent(k, () => v));

    body['af_id'] = await deviceUid() ?? '';
    body['bundle_id'] = RoostSetup.bundleId;
    body['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    body['store_id'] = RoostSetup.marketId;
    body['locale'] = locale;

    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
    }
    final String project = RoostSetup.messagingProject;
    if (project.isNotEmpty) {
      body['firebase_project_id'] = project;
    }

    if (kDebugMode) {
      debugPrint('[TrailScope] gate body: ${jsonEncode(body)}');
    }
    return body;
  }

  Future<Map<String, dynamic>?> _gcdRetry() async {
    try {
      final String? deviceId = await deviceUid();
      if (deviceId == null) return null;
      final String appId = Platform.isIOS
          ? RoostSetup.appStoreNumericId
          : RoostSetup.bundleId;
      final String url = revealGcdUrl(appId, deviceId);
      if (url.isEmpty) return null;

      final dynamic response = await plumeAgent.get(
        Uri.parse(url),
        headers: <String, String>{
          'authorization': 'Bearer ${RoostSetup.attributionKey}',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  void _resolveInstall(Map<String, dynamic> data) {
    if (!_installReady.isCompleted) _installReady.complete(data);
  }

  void _resolveDeepLink() {
    if (!_deepLinkReady.isCompleted) _deepLinkReady.complete();
  }

  static Map<String, dynamic> _flatten(dynamic raw) {
    if (raw is! Map) return <String, dynamic>{};
    final dynamic inner = raw['payload'] ?? raw['data'] ?? raw;
    if (inner is Map) {
      return inner.map(
        (dynamic k, dynamic v) => MapEntry<String, dynamic>(k.toString(), v),
      );
    }
    return <String, dynamic>{};
  }
}
