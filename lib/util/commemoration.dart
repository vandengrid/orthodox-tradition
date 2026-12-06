/// Reduces one of the day's HTML commemoration lists (`ru_*_holiday` /
/// `en_*_holiday`, as surfaced by `DayInfo`) to a single plain-text primary
/// name, for the compact month view where the full HTML list does not fit.
///
/// The source is HTML: bullet-separated entries joined by CRLF, each an
/// `<a href="activity-run://…">Name</a>` with Typikon sigils ("• (+)", "•")
/// and, for great feasts, red uppercase `<FONT>` spans. This keeps the first
/// entry, strips the markup and the leading bullet/sigil, and collapses
/// whitespace. Returns '' for an empty cell ('' / '#').
String primaryCommemoration(String html) {
  final trimmed = html.trim();
  if (trimmed.isEmpty || trimmed == '#') return '';
  var s = trimmed.split(RegExp(r'\r?\n')).first; // the first (primary) entry
  s = s.replaceAll(RegExp(r'<[^>]+>'), ' '); // drop tags
  s = s
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'");
  // Strip the leading bullet and Typikon rank sigil so the name leads. The
  // sigils are "(+)" (great), "+" (vigil), "(:·"/"(·" (polyeleos/doxology); the
  // source data also has malformed ones (e.g. "• +)" for the Beheading), so
  // remove any run of bullet/sigil punctuation rather than matching exact forms.
  s = s.replaceFirst(RegExp(r'^[\s•·()+:*]+'), '');
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}
