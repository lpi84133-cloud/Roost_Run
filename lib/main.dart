import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/loading_screen.dart';
import 'services/storage.dart';

/// Global storage instance. Created once at start-up; everything is local so
/// the whole game works without an internet connection.
late final Storage storage;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  storage = await Storage.create();

  // Loading screen is allowed in both orientations, so we keep the app free to
  // rotate here. The gameplay screen locks itself to portrait on entry.
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  // Draw edge-to-edge with a transparent status/navigation bar everywhere so
  // every screen's own full-bleed artwork shows through cleanly instead of
  // sitting behind a mismatched opaque OS bar.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  runApp(const RoostRunApp());
}

class RoostRunApp extends StatelessWidget {
  const RoostRunApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Roost Run',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'sans-serif',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4FC3F7),
          brightness: Brightness.light,
        ),
      ),
      home: const LoadingScreen(),
    );
  }
}
