import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../theme.dart';

/// Opens [url] in the platform's default browser. If nothing can handle it
/// (e.g. a device kept offline, or no browser), the address is copied to the
/// clipboard with a snackbar rather than failing silently — the same fallback
/// the About screen uses for its upstream link.
Future<void> openExternalUrl(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  final copied = AppLocalizations.of(context).linkCopied;
  final uri = Uri.tryParse(url.trim());
  var opened = false;
  if (uri != null) {
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
  }
  if (opened) return;
  await Clipboard.setData(ClipboardData(text: url));
  messenger.showSnackBar(SnackBar(content: Text(copied)));
}

/// Matches http(s) URLs when linkifying plain text.
final _urlRe = RegExp(r'https?://[^\s<>"]+');

/// One run of a string: plain text or a URL.
class LinkSpan {
  final String text;
  final bool isUrl;
  const LinkSpan(this.text, this.isUrl);
}

/// Splits [text] into alternating plain / URL runs. Pure, so it is unit-tested.
List<LinkSpan> splitLinks(String text) {
  final out = <LinkSpan>[];
  var last = 0;
  for (final m in _urlRe.allMatches(text)) {
    if (m.start > last) out.add(LinkSpan(text.substring(last, m.start), false));
    out.add(LinkSpan(m.group(0)!, true));
    last = m.end;
  }
  if (last < text.length) out.add(LinkSpan(text.substring(last), false));
  return out;
}

/// Renders [text] with any http(s) URL turned into a tappable, underlined link
/// that opens externally (via [openExternalUrl]). Non-URL text keeps [style].
class LinkText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  const LinkText(this.text, {super.key, this.style});

  @override
  State<LinkText> createState() => _LinkTextState();
}

class _LinkTextState extends State<LinkText> {
  final _recognizers = <TapGestureRecognizer>[];

  void _clearRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clearRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Recognizers are owned by this state and rebuilt each build, so dispose the
    // previous set before making a new one.
    _clearRecognizers();
    final linkStyle = TextStyle(
      color: emphasisColor(context),
      decoration: TextDecoration.underline,
    );
    final spans = <InlineSpan>[];
    for (final part in splitLinks(widget.text)) {
      if (!part.isUrl) {
        spans.add(TextSpan(text: part.text));
        continue;
      }
      final recognizer = TapGestureRecognizer()
        ..onTap = () => openExternalUrl(context, part.text);
      _recognizers.add(recognizer);
      spans.add(TextSpan(
          text: part.text, style: linkStyle, recognizer: recognizer));
    }
    return Text.rich(TextSpan(style: widget.style, children: spans));
  }
}
