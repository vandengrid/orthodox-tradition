import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import '../router.dart';
import '../theme.dart';

/// Turns the newlines in the stored markup into `<br>`.
///
/// The database is not consistent about this: `tropari_kondaki_day` uses CRLF
/// while the gospel-reading columns use bare LF. Handling only CRLF silently
/// dropped every line break in the readings, collapsing four separate citations
/// into one run-on paragraph. Ordered longest-first so a CRLF does not produce
/// two breaks.
String newlinesToBreaks(String html) =>
    html.replaceAll('\r\n', '<br>').replaceAll('\n', '<br>').replaceAll('\r', '<br>');

/// Renders the HTML fragments stored in the database (with `<FONT COLOR>`,
/// `<b>`, `<i>`, `<p>`, `<br>` and `activity-run://` anchor links).
///
/// The stored markup was authored for a light background and bakes the
/// liturgical red in as a literal colour, so it is remapped for the night theme
/// before rendering — see [remapContentColors].
class HtmlView extends StatelessWidget {
  final String html;
  final bool churchSlavonic;
  final double textScale;
  final double lineHeight;

  const HtmlView(
    this.html, {
    super.key,
    this.churchSlavonic = false,
    this.textScale = 1.0,
    this.lineHeight = 1.4,
  });

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.bodyLarge!;
    final brightness = Theme.of(context).brightness;
    final prepared = remapContentColors(
      newlinesToBreaks(html),
      brightness,
    );
    return HtmlWidget(
      prepared,
      // No key or `rebuildTriggers` here on purpose. It looks like the remap
      // above would need help surviving a live day/night toggle — HtmlWidget
      // caches its built tree — but `HtmlWidget.rebuildTriggers` already
      // includes `html`, and `didUpdateWidget` invalidates the cache whenever
      // that list changes. Since `prepared` differs between brightnesses, a
      // toggle re-parses on its own. Verified by removing the belt-and-braces
      // version and watching the live-flip test in `test/html_view_test.dart`
      // still pass; a `ValueKey(brightness)` would additionally have torn down
      // the element subtree, on top of the re-parse the package already does.
      textStyle: base.copyWith(
        fontSize: (base.fontSize ?? 16) * textScale,
        fontFamily: churchSlavonic ? 'Ponomar' : null,
        height: lineHeight,
      ),
      onTapUrl: (url) {
        ActivityRouter.open(context, url);
        return true;
      },
    );
  }
}
