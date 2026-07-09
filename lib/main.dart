import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'frame/roost_run_app.dart';
import 'relay/alert_beacon.dart';
import 'relay/plume_agent.dart';
import 'relay/portal_call.dart';
import 'relay/roost_safe.dart';
import 'relay/trail_scope.dart';
import 'relay/wire_gauge.dart';
import 'services/storage.dart';

/// Process-wide game storage. Populated in [main] before the widget
/// tree is built so the game screens can read it synchronously.
late final Storage storage;

// Boot sequence — order matters:
//   1. WidgetsFlutterBinding — required before any plugin call.
//   2. Firebase + App Check (wrapped in try/catch; the app must boot
//      even before Firebase credentials arrive).
//   3. System UI — edge-to-edge with transparent bars so full-bleed
//      artwork on every screen renders cleanly.
//   4. Orientation whitelist — all four values on the shell so the
//      loading + push-invite + no-wifi + WebView screens rotate. The
//      game itself re-locks to portrait when it opens.
//   5. plumeAgent.warm() — builds the forged device UA used by both
//      the config POST and the WebView.
//   6. RoostSafe.warmUp() — reads SharedPreferences into memory so
//      IntroStage can decide the route on the first frame with no
//      async gap.
//   7. Storage.create() — loads the game's persistent preferences so
//      the game screens can access it via the top-level `storage`
//      variable.
//   8. Bridges are constructed but not booted here; AlertBeacon and
//      TrailScope run from inside IntroStage after the UI is up.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
    );
  } catch (_) {
    // Firebase not yet configured — gray flow degrades to the game.
  }

  await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  await plumeAgent.warm();

  final RoostSafe safe = RoostSafe();
  await safe.warmUp();

  storage = await Storage.create();

  final WireGauge wire = WireGauge();
  final TrailScope trail = TrailScope();
  final PortalCall portal = PortalCall(safe);
  final AlertBeacon beacon = AlertBeacon(safe);

  runApp(RoostRunApp(
    safe: safe,
    wire: wire,
    trail: trail,
    portal: portal,
    beacon: beacon,
  ));
}
