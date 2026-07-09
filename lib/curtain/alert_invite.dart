import 'package:flutter/material.dart';

import '../app_paths.dart';
import '../relay/alert_beacon.dart';
import '../relay/roost_safe.dart';
import '../relay/wire_gauge.dart';
import '../setup/roost_setup.dart';
import 'portal_screen.dart';
import 'roost_pill.dart';

/// Push-permission promo shown once before entering the WebView on gray
/// mode. Accept invokes the OS permission dialog; Skip arms a 3-day
/// cooldown. Either action forwards to [PortalScreen].
///
/// Both buttons are laid out horizontally centered on the actual screen
/// (no SafeArea in landscape) because the horizontal SafeArea inset
/// would knock the buttons off the visual center on devices with a side
/// punch-hole camera.
class AlertInvite extends StatelessWidget {
  const AlertInvite({
    super.key,
    required this.safe,
    required this.beacon,
    required this.wire,
    required this.destinationLink,
  });

  final RoostSafe safe;
  final AlertBeacon beacon;
  final WireGauge wire;
  final String destinationLink;

  Future<void> _accept(BuildContext context) async {
    final bool granted = await beacon.requestGrant();
    if (!granted) {
      await safe.writeAlertCooldownUntil(_cooldownStamp());
    }
    if (context.mounted) _proceed(context);
  }

  Future<void> _skip(BuildContext context) async {
    await safe.writeAlertCooldownUntil(_cooldownStamp());
    if (context.mounted) _proceed(context);
  }

  int _cooldownStamp() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000 +
      RoostSetup.alertInviteCooldown;

  void _proceed(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PortalScreen(
          destinationLink: destinationLink,
          safe: safe,
          beacon: beacon,
          wire: wire,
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
        ? AppPaths.horizontalNotifications
        : AppPaths.verticalNotifications;

    // Accept width: 72% portrait, 34% landscape (clamped so it stays a
    // sensible tap target across screen sizes).
    final double acceptWidth = landscape
        ? (size.width * 0.34).clamp(220, 420)
        : (size.width * 0.72).clamp(240, 440);

    final Widget buttons = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        RoostPill(
          label: 'Accept',
          compact: landscape,
          width: acceptWidth,
          onTap: () => _accept(context),
        ),
        SizedBox(height: landscape ? 10 : 14),
        RoostPill(
          label: 'Skip',
          compact: true,
          subdued: true,
          width: acceptWidth * 0.7,
          onTap: () => _skip(context),
        ),
      ],
    );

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
          // Landscape: keep buttons on the true horizontal center by
          // going full-width Positioned + centered child; portrait may
          // safely use SafeArea because the notch is on the short edge.
          Positioned(
            left: 0,
            right: 0,
            bottom: landscape ? size.height * 0.08 : size.height * 0.09,
            child: Center(child: buttons),
          ),
        ],
      ),
    );
  }
}
