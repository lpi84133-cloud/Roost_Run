import 'package:flutter/material.dart';

/// Primary call-to-action pill for the shell (gray-mode) screens.
///
/// Uses a warm rooster-orange gradient with a chunky white border so the
/// button reads on any background. Press animation is an AnimatedScale
/// (no Material ripple) — GestureDetector gives us precise control over
/// enter/leave/cancel states, which InkWell does not.
class RoostPill extends StatefulWidget {
  const RoostPill({
    super.key,
    required this.label,
    required this.onTap,
    this.compact = false,
    this.width,
    this.subdued = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool compact;
  final double? width;

  /// Uses a darker/quieter gradient — the visual weight difference (not
  /// opacity!) between primary and secondary buttons the spec calls for.
  final bool subdued;

  @override
  State<RoostPill> createState() => _RoostPillState();
}

class _RoostPillState extends State<RoostPill> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    final List<Color> gradient = widget.subdued
        ? const <Color>[Color(0xFF6E3A2C), Color(0xFF3D1F17)]
        : const <Color>[Color(0xFFFFB347), Color(0xFFE85A1E)];

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _scale = 0.96),
      onTapCancel: () => setState(() => _scale = 1.0),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 80),
        child: Container(
          width: widget.width,
          height: widget.compact ? 48 : 56,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradient,
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.85),
              width: 2,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: (widget.subdued
                        ? const Color(0xFF20100A)
                        : const Color(0xFF7B2A0F))
                    .withValues(alpha: 0.55),
                offset: const Offset(0, 4),
                blurRadius: 0,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.32),
                offset: const Offset(0, 5),
                blurRadius: 12,
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Text(
                widget.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: widget.compact ? 16 : 18,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                  height: 1.0,
                  shadows: const <Shadow>[
                    Shadow(
                      color: Color(0x88000000),
                      offset: Offset(0, 2),
                      blurRadius: 3,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
