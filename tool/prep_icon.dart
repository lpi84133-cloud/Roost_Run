import 'dart:io';
import 'package:image/image.dart' as img;

/// Builds an adaptive-icon foreground that fills the whole icon surface.
///
/// Android scales the adaptive foreground layer down into its safe zone
/// (~66%), which normally leaves empty edges. To make the launcher icon
/// look edge-to-edge, we pre-zoom the source so that after that scaling the
/// artwork still fills the visible masked area.
void main() {
  final srcFile = File('assets/Icon.png');
  final src = img.decodePng(srcFile.readAsBytesSync());
  if (src == null) {
    stderr.writeln('Could not decode assets/Icon.png');
    exit(1);
  }

  stdout.writeln('Source icon: ${src.width}x${src.height}');

  // Work on a large square canvas for crisp results.
  const canvas = 1024;
  final square = img.copyResizeCropSquare(src, size: canvas);

  // Zoom factor compensates Android's adaptive safe-zone down-scaling so the
  // artwork bleeds to the edges of the icon with no empty borders.
  const zoom = 1.5;
  final zoomedSize = (canvas * zoom).round();
  final zoomed = img.copyResize(
    square,
    width: zoomedSize,
    height: zoomedSize,
    interpolation: img.Interpolation.cubic,
  );

  final dx = ((zoomed.width - canvas) / 2).round();
  // Bias the crop window upward (i.e. keep more of the top of the source)
  // so the character's head/comb - which sits close to the top edge of the
  // artwork - isn't clipped once Android masks the icon into a circle. This
  // shifts the whole subject a little lower within the final square.
  const verticalBiasUp = 230;
  final centeredDy = ((zoomed.height - canvas) / 2).round();
  final dy = (centeredDy - verticalBiasUp).clamp(0, zoomed.height - canvas);
  final foreground = img.copyCrop(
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
