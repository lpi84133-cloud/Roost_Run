import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_paths.dart';
import '../curtain/alert_invite.dart';
import '../curtain/offline_notice.dart';
import '../curtain/portal_screen.dart';
import '../screens/home_screen.dart';
import '../relay/alert_beacon.dart';
import '../relay/portal_call.dart';
import '../relay/roost_safe.dart';
import '../relay/trail_scope.dart';
import '../relay/wire_gauge.dart';
import '../reply/portal_reply.dart';
import '../reply/run_mode.dart';

/// Loading screen + routing engine.
///
/// This is where the state machine documented in
/// `.cursor/rules/android_gray_guide.md` §"Gray Flow State Machine" is
/// implemented end-to-end. On offline-first-launch the very first frame
/// must be the No-Wi-Fi screen — do NOT weaken this by awaiting anything
/// slow before the connectivity check.
class IntroStage extends StatefulWidget {
  const IntroStage({
    super.key,
    required this.safe,
    required this.wire,
    required this.trail,
    required this.portal,
    required this.beacon,
  });

  final RoostSafe safe;
  final WireGauge wire;
  final TrailScope trail;
  final PortalCall portal;
  final AlertBeacon beacon;

  @override
  State<IntroStage> createState() => _IntroStageState();
}

class _IntroStageState extends State<IntroStage>
    with SingleTickerProviderStateMixin {
  double _bar = 0.05;
  bool _routed = false;
  late final AnimationController _dotsController;

  @override
  void initState() {
    super.initState();
    _dotsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    widget.beacon.onTokenRefresh = _repostWithFreshToken;
    _run();
  }

  @override
  void dispose() {
    widget.beacon.onTokenRefresh = null;
    _dotsController.dispose();
    super.dispose();
  }

  void _push(double value) {
    if (mounted) setState(() => _bar = value);
  }

  Future<void> _run() async {
    await widget.beacon.ignite();
    _push(0.2);

    switch (widget.safe.currentMode()) {
      case RunMode.native:
        await _routeNative(startAt: 0.4);
        break;
      case RunMode.portal:
        await _routeReturningPortal();
        break;
      case RunMode.blank:
        await _routeFirstLaunch();
        break;
    }
  }

  Future<void> _routeFirstLaunch() async {
    // Connectivity gate BEFORE any AppsFlyer / config work. If the
    // device is offline right after a OneLink install, the very first
    // pixel must be the No-Wi-Fi screen — the pipeline is idempotent so
    // Retry rebuilds this whole widget and re-runs the check.
    if (!await widget.wire.isReachable()) {
      _pushOffline();
      return;
    }
    _push(0.4);

    await widget.trail.spark();
    await Future.wait<void>(<Future<void>>[
      widget.trail.waitForInstall(),
      widget.trail.waitForDeepLink(),
    ]);
    _push(0.7);

    final PortalReply reply = await _askGate();
    if (reply.pass && reply.hasDestination) {
      await widget.safe.commitMode(RunMode.portal);
      _push(1.0);
      await _linger();
      _openPortal(reply.destination!);
    } else {
      await widget.safe.commitMode(RunMode.native);
      await _routeNative(startAt: 0.85);
    }
  }

  Future<void> _routeReturningPortal() async {
    if (!await widget.wire.isReachable()) {
      _push(1.0);
      _pushOffline();
      return;
    }
    _push(0.4);

    // Cold-start push tap wins over any cached / freshly-fetched link.
    final String? pending = await widget.safe.takePendingLink();
    if (pending != null) {
      _push(1.0);
      await _linger();
      _openPortal(pending);
      return;
    }

    final String? cached = await widget.safe.readCachedLink();

    await widget.trail.spark();
    await Future.wait<void>(<Future<void>>[
      widget.trail.waitForInstall(seconds: 10),
      widget.trail.waitForDeepLink(),
    ]);
    _push(0.7);

    final PortalReply reply = await _askGate();
    _push(1.0);
    await _linger();

    if (reply.pass && reply.hasDestination) {
      _openPortal(reply.destination!);
    } else if (cached != null && cached.isNotEmpty) {
      _openPortal(cached);
    } else {
      _pushOffline();
    }
  }

  Future<PortalReply> _askGate() async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body = await widget.trail.composeGateBody(
      locale: locale,
      pushToken: widget.beacon.token,
    );
    return widget.portal.query(body);
  }

  Future<void> _repostWithFreshToken(String token) async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body = await widget.trail.composeGateBody(
      locale: locale,
      pushToken: token,
    );
    widget.portal.query(body);
  }

  Future<void> _linger() =>
      Future<void>.delayed(const Duration(milliseconds: 350));

  Future<void> _routeNative({required double startAt}) async {
    _push(startAt);
    await SystemChrome.setPreferredOrientations(
      const <DeviceOrientation>[
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ],
    );
    await _warmImages();
    _push(1.0);
    await _linger();
    if (_routed || !mounted) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
    );
  }

  Future<void> _warmImages() async {
    for (final String path in AppPaths.warmUp) {
      if (!mounted) return;
      try {
        await precacheImage(AssetImage(path), context);
      } catch (_) {}
    }
  }

  void _openPortal(String link) {
    if (_routed || !mounted) return;
    _routed = true;
    if (widget.safe.shouldOfferAlertInvite()) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => AlertInvite(
            safe: widget.safe,
            beacon: widget.beacon,
            wire: widget.wire,
            destinationLink: link,
          ),
        ),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PortalScreen(
            destinationLink: link,
            safe: widget.safe,
            beacon: widget.beacon,
            wire: widget.wire,
          ),
        ),
      );
    }
  }

  void _pushOffline() {
    if (_routed || !mounted) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OfflineNotice(
          onRetryBuild: (_) => IntroStage(
            safe: widget.safe,
            wire: widget.wire,
            trail: widget.trail,
            portal: widget.portal,
            beacon: widget.beacon,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final Size size = mq.size;
    final bool landscape = mq.orientation == Orientation.landscape;
    final String bg = landscape
        ? AppPaths.horizontalLoading
        : AppPaths.verticalLoading;

    // Loading indicator sits on the true horizontal center in landscape
    // (no SafeArea) so a side punch-hole does not offset it.
    return Scaffold(
      backgroundColor: const Color(0xFF120A08),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            bg,
            fit: BoxFit.cover,
            width: size.width,
            height: size.height,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0x99000000)],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: landscape ? size.height * 0.14 : size.height * 0.16,
            child: Center(
              child: SizedBox(
                width: landscape
                    ? (size.width * 0.5).clamp(260, 560)
                    : (size.width * 0.82).clamp(240, 460),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    AnimatedBuilder(
                      animation: _dotsController,
                      builder: (BuildContext context, _) {
                        final int step = (_dotsController.value * 4).floor() % 4;
                        return Text(
                          'Loading${'.' * step}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                            height: 1.0,
                            shadows: <Shadow>[
                              Shadow(
                                color: Color(0x99000000),
                                offset: Offset(0, 2),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    _ProgressStripe(value: _bar),
                    const SizedBox(height: 8),
                    Text(
                      '${(_bar * 100).clamp(0, 100).toInt()}%',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        shadows: <Shadow>[
                          Shadow(
                            color: Color(0x88000000),
                            offset: Offset(0, 1),
                            blurRadius: 3,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressStripe extends StatelessWidget {
  const _ProgressStripe({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        return Container(
          height: 20,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.85),
              width: 2,
            ),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
              width: c.maxWidth * value.clamp(0.0, 1.0),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xFFFFB347), Color(0xFFE85A1E)],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        );
      },
    );
  }
}
