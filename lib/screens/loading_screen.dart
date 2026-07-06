import 'package:flutter/material.dart';

import '../app_assets.dart';
import 'home_screen.dart';

/// Splash / loading screen.
///
/// * Works in both portrait and landscape (a dedicated artwork is shown for
///   each orientation).
/// * A horizontal progress bar fills strictly from left to right, stage by
///   stage, starting empty and reaching a full 100% only right before the game
///   is launched.
/// * "Loading" (with animated dots) sits above the bar, the percentage sits
///   below it, and both stay perfectly in sync with the bar.
/// * The whole sequence is capped well under 10 seconds and can never get
///   stuck (e.g. at 97%) because the controller always animates to 1.0.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _progress;
  bool _navigated = false;

  bool _precacheStarted = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      // Comfortably below the 10 second ceiling.
      duration: const Duration(milliseconds: 5200),
    );

    // Staged progress: quick bursts separated by short holds so the bar and
    // the percentage advance "step by step" and always finish at exactly 1.0.
    _progress = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: 0.18)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 14,
      ),
      TweenSequenceItem(tween: ConstantTween(0.18), weight: 6),
      TweenSequenceItem(
        tween: Tween(begin: 0.18, end: 0.42)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 16,
      ),
      TweenSequenceItem(tween: ConstantTween(0.42), weight: 5),
      TweenSequenceItem(
        tween: Tween(begin: 0.42, end: 0.68)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 16,
      ),
      TweenSequenceItem(tween: ConstantTween(0.68), weight: 5),
      TweenSequenceItem(
        tween: Tween(begin: 0.68, end: 0.88)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 14,
      ),
      TweenSequenceItem(tween: ConstantTween(0.88), weight: 5),
      TweenSequenceItem(
        tween: Tween(begin: 0.88, end: 1.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 13,
      ),
    ]).animate(_controller);

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _goToHome();
      }
    });

    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Decode every game asset once while the splash animation plays, so the
    // first real gameplay frame never has to stall on image decoding. This is
    // the main source of the perceived jank right after loading finishes.
    if (!_precacheStarted) {
      _precacheStarted = true;
      _precacheAssets();
    }
  }

  Future<void> _precacheAssets() async {
    final paths = <String>{
      AppAssets.gameName,
      AppAssets.chicken,
      AppAssets.coin,
      AppAssets.powerMagnet,
      AppAssets.powerShield,
      AppAssets.powerSpeed,
      ...AppAssets.backgrounds,
      ...AppAssets.obstacles,
    };
    for (final path in paths) {
      if (!mounted) return;
      try {
        await precacheImage(AssetImage(path), context);
      } catch (_) {
        // Non-fatal: worst case that single asset decodes lazily later.
      }
    }
  }

  void _goToHome() {
    if (_navigated || !mounted) return;
    _navigated = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, _, _) => const HomeScreen(),
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1B2A),
      body: OrientationBuilder(
        builder: (context, orientation) {
          final bool isLandscape = orientation == Orientation.landscape;
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                isLandscape
                    ? AppAssets.horizontalLoading
                    : AppAssets.verticalLoading,
                fit: BoxFit.cover,
              ),
              SafeArea(
                child: isLandscape
                    ? _buildLandscape(context)
                    : _buildPortrait(context),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPortrait(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return Align(
      // Pushed further down and enlarged so it never competes with the logo.
      alignment: const Alignment(0, 0.84),
      child: _LoadingIndicator(
        progress: _progress,
        barWidth: width * 0.74,
        barHeight: 24,
        labelSize: 24,
        percentSize: 19,
      ),
    );
  }

  Widget _buildLandscape(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    // Moved well below the logo/artwork centre and enlarged so it reads
    // clearly without ever overlapping the "Roost Run" logo above it.
    return Align(
      alignment: const Alignment(0, 0.86),
      child: _LoadingIndicator(
        progress: _progress,
        barWidth: width * 0.54,
        barHeight: 26,
        labelSize: 23,
        percentSize: 18,
      ),
    );
  }
}

class _LoadingIndicator extends StatelessWidget {
  const _LoadingIndicator({
    required this.progress,
    required this.barWidth,
    required this.barHeight,
    required this.labelSize,
    required this.percentSize,
  });

  final Animation<double> progress;
  final double barWidth;
  final double barHeight;
  final double labelSize;
  final double percentSize;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      builder: (context, _) {
        final value = progress.value.clamp(0.0, 1.0);
        final percent = (value * 100).round();
        // Animated dots after "Loading" driven by the same progress value.
        final dotCount = ((value * 24).floor() % 4);
        final dots = '.' * dotCount;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Top: "Loading..." label.
            Text(
              'Loading$dots',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: labelSize,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 1.5,
                shadows: const [
                  Shadow(
                    color: Colors.black87,
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
            ),
            SizedBox(height: barHeight * 0.7),
            // Middle: horizontal progress bar, filling left -> right.
            _ProgressBar(
              value: value,
              width: barWidth,
              height: barHeight,
            ),
            SizedBox(height: barHeight * 0.55),
            // Bottom: percentage, kept in sync with the bar.
            Text(
              '$percent%',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: percentSize,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 1.0,
                shadows: const [
                  Shadow(
                    color: Colors.black87,
                    blurRadius: 5,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({
    required this.value,
    required this.width,
    required this.height,
  });

  final double value;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(height);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: radius,
        border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ClipRRect(
          borderRadius: radius,
          child: FractionallySizedBox(
            widthFactor: value <= 0 ? 0.0001 : value,
            heightFactor: 1,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: const LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Color(0xFFFFE082),
                    Color(0xFFFFB300),
                    Color(0xFFFF8F00),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
