import 'package:flutter/material.dart';

import '../util/demo.dart';

/// Store-screenshot demo mode only: lays the whole interface out at the logical
/// width of the real device a capture stands for (`DEMO_WIDTHS`, taken from
/// tool/store/screenshot_specs.json), then draws it at the capture's pixel size.
///
/// A capture window has the store's pixel size but the capturing monitor's
/// scale, so without this a 1080x1920 "phone" shot is laid out ~740 dp wide --
/// small text, and the tablet month grid that a 384 dp phone never shows. With
/// it, the 1080x1920 shot is laid out 384 dp wide like a Galaxy S23 Ultra, the
/// iPhone shot 440 pt, the iPad shot 1032 pt, the Windows shot like its own
/// 1000 px window.
///
/// Portrait captures (phones, tablets) also get the mobile visual density and
/// padded 48 dp tap targets: Flutter gives desktop builds compact density and
/// shrink-wrapped targets, which pack the toolbar buttons 40 dp apart instead
/// of a phone's 48.
///
/// It is a transform, not an upscaled bitmap, so text stays sharp. Sizes not
/// listed, and every normal run of the app, pass [child] through untouched.
class DemoZoom extends StatelessWidget {
  const DemoZoom({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!Demo.enabled) return child;
    final mq = MediaQuery.of(context);
    final size = mq.size;
    // Unlisted sizes keep their own width (zoom 1) but the same widget shape,
    // so switching presets in one run never rebuilds the app's subtree.
    final device = Demo.deviceFor(
      (size.width * mq.devicePixelRatio).round(),
      (size.height * mq.devicePixelRatio).round(),
    );
    final target = device?.logicalWidth ?? size.width;

    final zoom = size.width / target;
    final zoomed = Size(target, size.height / zoom);
    final theme = Theme.of(context);
    final mobile = zoom != 1 && size.height > size.width;
    // The device's own status bar / gesture bar, so content sits where it does
    // on the phone; otherwise the window's (none on a desktop window).
    final insets = device == null
        ? null
        : EdgeInsets.only(top: device.insetTop, bottom: device.insetBottom);
    return MediaQuery(
      data: mq.copyWith(
        size: zoomed,
        devicePixelRatio: mq.devicePixelRatio * zoom,
        padding: insets ?? mq.padding / zoom,
        viewPadding: insets ?? mq.viewPadding / zoom,
        viewInsets: mq.viewInsets / zoom,
      ),
      child: ClipRect(
        child: Transform.scale(
          scale: zoom,
          alignment: Alignment.topLeft,
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: zoomed.width,
            maxWidth: zoomed.width,
            minHeight: zoomed.height,
            maxHeight: zoomed.height,
            child: Theme(
              data: mobile
                  ? theme.copyWith(
                      visualDensity: VisualDensity.standard,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                    )
                  : theme,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
