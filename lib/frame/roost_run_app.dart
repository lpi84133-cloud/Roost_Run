import 'package:flutter/material.dart';

import '../relay/alert_beacon.dart';
import '../relay/portal_call.dart';
import '../relay/roost_safe.dart';
import '../relay/trail_scope.dart';
import '../relay/wire_gauge.dart';
import '../setup/roost_setup.dart';
import 'intro_stage.dart';

/// Root widget. Owns the long-lived services and hands them to the
/// intro stage. The MaterialApp title is sourced from [RoostSetup] so it
/// stays in sync with the Play listing / android:label.
class RoostRunApp extends StatelessWidget {
  const RoostRunApp({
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
  Widget build(BuildContext context) {
    return MaterialApp(
      title: RoostSetup.displayName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'sans-serif',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE85A1E),
          brightness: Brightness.light,
        ),
      ),
      home: IntroStage(
        safe: safe,
        wire: wire,
        trail: trail,
        portal: portal,
        beacon: beacon,
      ),
    );
  }
}
