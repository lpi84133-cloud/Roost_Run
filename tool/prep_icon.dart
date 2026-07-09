import 'dart:io';
import 'package:image/image.dart' as img;

/// Builds an adaptive-icon foreground from assets/icon2.png.
///
/// Android scales the adaptive foreground layer down to its ~66% safe zone.
/// To make the icon look edge-to-edge we pre-zoom the source so that after
/// Android's downscale the chicken still fills the visible masked area.
/// zoom=1.55 → after Android's ~0.66 reduction the bird fills ~100 % of mask.
void main() {
  final File source = File('assets/icon2.png');
  final img.Image? decoded = img.decodePng(source.readAsBytesSync());
  if (decoded == null) {
    stderr.writeln('Could not decode assets/icon2.png');
    exit(1);
  }

  stdout.writeln('Source: ${decoded.width}x${decoded.height}');

  const int canvas = 1024;
  const double zoom = 1.58; // compensates Android adaptive safe-zone shrink

  final int zoomedSize = (canvas * zoom).round();

  // Square-crop → upscale
  final img.Image squared = img.copyResizeCropSquare(decoded, size: canvas);
  final img.Image zoomed = img.copyResize(
    squared,
    width: zoomedSize,
    height: zoomedSize,
    interpolation: img.Interpolation.cubic,
  );

  // Center-crop back to canvas; shift crop slightly upward so the comb
  // is fully visible (verticalBias > 0 moves crop window up = shows more top).
  final int dx = ((zoomed.width - canvas) / 2).round();
  const int verticalBias = 60; // px to raise the crop window
  final int baseDy = ((zoomed.height - canvas) / 2).round();
  final int dy = (baseDy - verticalBias).clamp(0, zoomed.height - canvas);

  final img.Image foreground = img.copyCrop(
    zoomed,
    x: dx,
    y: dy,
    width: canvas,
    height: canvas,
  );

  File('assets/icon_foreground.png')
      .writeAsBytesSync(img.encodePng(foreground));
  stdout.writeln('Wrote assets/icon_foreground.png (${canvas}x$canvas)');
}
