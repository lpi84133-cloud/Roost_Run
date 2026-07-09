import 'package:flutter/material.dart';

import '../app_paths.dart';
import 'roost_pill.dart';

/// Full-screen "no connection" screen with orientation-aware background.
///
/// Landscape does NOT use SafeArea — instead the Retry pill is centered
/// horizontally with a proportional bottom offset, so devices with punch-
/// hole cameras on the long edge don't shift the button off-axis. The
/// portrait layout uses SafeArea because the notch inset is on the short
/// edge where centering absorbs it naturally.
class OfflineNotice extends StatefulWidget {
  const OfflineNotice({super.key, required this.onRetryBuild});

  final WidgetBuilder onRetryBuild;

  @override
  State<OfflineNotice> createState() => _OfflineNoticeState();
}

class _OfflineNoticeState extends State<OfflineNotice> {
  bool _spinning = false;

  Future<void> _retry() async {
    if (_spinning) return;
    setState(() => _spinning = true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.onRetryBuild),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final Size size = mq.size;
    final bool landscape = mq.orientation == Orientation.landscape;
    final String bg = landscape
        ? AppPaths.horizontalNoWifi
        : AppPaths.verticalNoWifi;

    final Widget retryPill = _spinning
        ? const SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              valueColor:
                  AlwaysStoppedAnimation<Color>(Color(0xFFFFB347)),
            ),
          )
        : RoostPill(
            label: 'Retry',
            onTap: _retry,
            width: landscape
                ? (size.width * 0.32).clamp(200, 380)
                : (size.width * 0.72).clamp(220, 380),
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
          // In landscape we intentionally skip SafeArea — the button is
          // horizontally centered in the true screen center so it can't
          // drift under a side notch.
          Positioned(
            left: 0,
            right: 0,
            bottom: landscape ? size.height * 0.10 : size.height * 0.08,
            child: Center(child: retryPill),
          ),
        ],
      ),
    );
  }
}
