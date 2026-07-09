import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'plume_agent.dart';
import 'roost_safe.dart';

/// Notification hub — Firebase Messaging + local display.
///
/// Cold-start taps (app was killed) stash the URL so the shell opens it
/// on the next boot. Warm taps (background/foreground) deliver the link
/// live via [onLiveLink] without persisting — push URLs are one-time and
/// must not leak into `savedUrl`.
///
/// The Android channel id below is a fingerprint constant and must
/// match `default_notification_channel_id` in AndroidManifest.xml. The
/// small icon points to `res/drawable/ic_notification.xml` which is a
/// dedicated silhouette, never the launcher icon.
class AlertBeacon {
  AlertBeacon(this._safe);

  final RoostSafe _safe;

  static const String channelId = 'roost_beacon';
  static const String channelName = 'Roost Run Alerts';
  static const String _smallIcon = '@drawable/ic_notification';

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _messaging;
  String? _token;
  bool _wired = false;

  void Function(String link)? onLiveLink;
  void Function(String token)? onTokenRefresh;

  String? get token => _token;

  Future<void> ignite() async {
    if (_wired) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _messaging = FirebaseMessaging.instance;
      FirebaseMessaging.onBackgroundMessage(_backgroundEntry);

      await _installLocalPlugin();

      _token = await _messaging!.getToken();
      _messaging!.onTokenRefresh.listen((String t) {
        _token = t;
        onTokenRefresh?.call(t);
      });

      FirebaseMessaging.onMessage.listen(_onForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_onWarmTap);

      final RemoteMessage? initial = await _messaging!.getInitialMessage();
      if (initial != null) _onColdTap(initial);

      _wired = true;
    } catch (_) {
      // Firebase not configured yet — pushes stay dormant, everything
      // else continues to run.
    }
  }

  Future<void> _installLocalPlugin() async {
    const AndroidInitializationSettings android =
        AndroidInitializationSettings(_smallIcon);
    const DarwinInitializationSettings ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _local.initialize(
      settings: const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (NotificationResponse resp) {
        final String? payload = resp.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final Map<String, dynamic> data =
              jsonDecode(payload) as Map<String, dynamic>;
          final String? link = data['url'] as String?;
          if (link != null && link.isNotEmpty) {
            onLiveLink?.call(link);
          }
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? androidPlugin =
          _local.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          channelId,
          channelName,
          description: 'Updates and offers',
          importance: Importance.high,
        ),
      );
    }
  }

  /// Requests the OS notification permission (Android 13+ shows the
  /// system dialog). Persists the outcome so the invite screen never
  /// loops on OS denial.
  Future<bool> requestGrant() async {
    if (_messaging == null) return false;
    final NotificationSettings result = await _messaging!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final AuthorizationStatus status = result.authorizationStatus;
    final bool granted = status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;

    await _safe.markAlertAllowed(granted);
    if (status == AuthorizationStatus.denied) {
      await _safe.markAlertOsBlocked();
    }
    return granted;
  }

  void _onForeground(RemoteMessage message) async {
    final RemoteNotification? n = message.notification;
    if (n == null || !Platform.isAndroid) return;

    AndroidNotificationDetails? details;
    final String? imageUrl = n.android?.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final Uint8List? bytes = await _pullImage(imageUrl);
      if (bytes != null) {
        details = AndroidNotificationDetails(
          channelId,
          channelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: _smallIcon,
          styleInformation: BigPictureStyleInformation(
            ByteArrayAndroidBitmap(bytes),
            largeIcon:
                const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          ),
        );
      }
    }

    details ??= const AndroidNotificationDetails(
      channelId,
      channelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: _smallIcon,
    );

    await _local.show(
      id: n.hashCode,
      title: n.title,
      body: n.body,
      notificationDetails: NotificationDetails(android: details),
      payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
    );
  }

  void _onColdTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link != null && link.isNotEmpty) {
      _safe.stashPendingLink(link);
    }
  }

  void _onWarmTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link != null && link.isNotEmpty) {
      onLiveLink?.call(link);
    }
  }

  Future<Uint8List?> _pullImage(String url) async {
    try {
      final dynamic res = await plumeAgent
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return res.bodyBytes as Uint8List;
    } catch (_) {}
    return null;
  }
}

@pragma('vm:entry-point')
Future<void> _backgroundEntry(RemoteMessage message) async {
  // Nothing to do — OS renders backgrounded notifications, taps are
  // processed on resume (warm) or boot (cold).
}
