import 'package:flutter/material.dart';

/// Width of the cross as a fraction of its height.
const double _crossAspect = 0.66;

/// The eight-pointed Orthodox cross: upper titulus board, the main crossbar,
/// and the slanted footrest whose raised end is on the viewer's left.
///
/// Drawn rather than loaded from a font so it scales cleanly and does not depend
/// on glyph coverage in the bundled symbol fonts.
class OrthodoxCross extends StatelessWidget {
  /// Height of the cross in logical pixels. Width follows the fixed aspect.
  final double size;

  /// Defaults to the ambient [IconTheme] colour, then to `onSurface`.
  final Color? color;

  const OrthodoxCross({super.key, this.size = 40, this.color});

  @override
  Widget build(BuildContext context) {
    final resolved = color ??
        IconTheme.of(context).color ??
        Theme.of(context).colorScheme.onSurface;
    // Excluded from semantics: both places it appears — the drawer header and the
    // splash — sit directly beside text that already names the app, so announcing
    // the glyph would only add a node in front of "Православная Традиция". Add a
    // `semanticLabel` parameter if it ever appears somewhere it carries meaning.
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size(size * _crossAspect, size),
        painter: _OrthodoxCrossPainter(resolved),
      ),
    );
  }
}

class _OrthodoxCrossPainter extends CustomPainter {
  final Color color;

  const _OrthodoxCrossPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    // Every coordinate is a fraction of the height, so the proportions hold at
    // any size. The vertical post runs the full height; the footrest slants up
    // towards the viewer's left.
    final h = size.height;
    final path = Path()
      ..addRect(Rect.fromLTRB(0.2925 * h, 0, 0.3675 * h, h))
      ..addRect(Rect.fromLTRB(0.2150 * h, 0.105 * h, 0.4450 * h, 0.175 * h))
      ..addRect(Rect.fromLTRB(0.0000 * h, 0.275 * h, 0.6600 * h, 0.365 * h))
      ..addPolygon(
        [
          Offset(0.145 * h, 0.6325 * h),
          Offset(0.515 * h, 0.7125 * h),
          Offset(0.515 * h, 0.7775 * h),
          Offset(0.145 * h, 0.6975 * h),
        ],
        true,
      );
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_OrthodoxCrossPainter oldDelegate) =>
      oldDelegate.color != color;
}
