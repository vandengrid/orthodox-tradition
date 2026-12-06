/// Splitting and formatting for `data_calendar.tropari_kondaki_day`.
///
/// That column holds every troparion and kontakion for one day as a single
/// **plain-text** blob — no markup at all — with the blocks for each addressee
/// separated by a line containing `***`:
///
/// ```
/// Апостолам от 70-ти Силу, Силуану, Крискенту, Епенету и Андронику
///
/// Тропарь, глас 3
///
/// Апо́столи святи́и,/ моли́те …
/// ***
/// Мученику Иоанну Воину
/// …
/// ```
///
/// The original app shows the day's troparia as a *list of links*, one per
/// addressee, and renders the liturgical labels in the liturgical red on the
/// page behind each link. Since the stored text carries no tags, that colour is
/// applied here rather than read from the data.
library;

/// One addressee's block of troparia and kontakia.
class TropariSection {
  /// First line of the block, e.g. "Мученику Иоанну Воину". Used as the link
  /// label in the day view and as the heading on the detail page.
  final String title;

  /// The rest of the block, still plain text.
  final String body;

  const TropariSection({required this.title, required this.body});
}

class Tropari {
  /// Line that separates one addressee's block from the next.
  static const separator = '***';

  /// Liturgical labels that head a stanza.
  ///
  /// Matched only at the start of a line and only when the remainder is short
  /// and slash-free, so a body line that happens to begin with one of these
  /// words is never mistaken for a heading.
  static const labels = <String>[
    'Ин тропарь',
    'Ин кондак',
    'Ин икос',
    'Тропарь',
    'Кондак',
    'Величание',
    'Стихира',
    'Задостойник',
    'Богородичен',
    'Молитва',
    'Припев',
    'Ипакои',
    'Седален',
    'Светилен',
    'Прокимен',
    'Догматик',
    'Икос',
    'Слава',
  ];

  /// Splits a day's blob into one section per addressee.
  ///
  /// A blob with no separator is a single section — 29 of the 360 days with
  /// troparia are like that, so this is the normal case, not a fallback.
  /// Returns an empty list for the `#` / `0` / empty sentinels.
  static List<TropariSection> split(String raw) {
    final text = raw.trim();
    if (text.isEmpty || text == '#' || text == '0') return const [];

    final normalised = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final blocks = normalised
        // Escaped: `***` is three regex quantifiers otherwise.
        .split(RegExp('^\\s*${RegExp.escape(separator)}\\s*\$',
            multiLine: true))
        .map((b) => b.trim())
        .where((b) => b.isNotEmpty);

    final out = <TropariSection>[];
    for (final block in blocks) {
      final lines = block.split('\n');
      final titleIndex = lines.indexWhere((l) => l.trim().isNotEmpty);
      if (titleIndex < 0) continue;
      out.add(TropariSection(
        title: lines[titleIndex].trim(),
        body: lines.skip(titleIndex + 1).join('\n').trim(),
      ));
    }
    return out;
  }

  /// Renders one section as HTML, with the title and the stanza labels in the
  /// liturgical accent.
  ///
  /// Emits the same `<FONT COLOR=#aa2c2c>` markup the rest of the database uses,
  /// so the night-theme remap in `remapContentColors` applies to it unchanged
  /// instead of needing a second colour path.
  static String toHtml(TropariSection section, {bool includeTitle = true}) {
    final buffer = StringBuffer();
    if (includeTitle) {
      buffer.write('<FONT COLOR=#aa2c2c><b>${_escape(section.title)}</b></FONT>');
      buffer.write('<br><br>');
    }
    final lines = section.body.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final label = labelOf(line);
      if (label == null) {
        buffer.write(_escape(line));
      } else {
        // Only the label itself is coloured; the ", глас 3" tail stays in the
        // body colour, matching the original app.
        buffer.write('<FONT COLOR=#aa2c2c>${_escape(label)}</FONT>');
        buffer.write(_escape(line.trimLeft().substring(label.length)));
      }
      if (i < lines.length - 1) buffer.write('<br>');
    }
    return buffer.toString();
  }

  /// The liturgical label heading [line], or `null` if it is not a heading.
  static String? labelOf(String line) {
    final trimmed = line.trimLeft();
    // Body verses carry the `/` and `//` stichera markers and run long; a
    // heading is a bare label plus at most a tone, e.g. "Ин тропарь, глас 8".
    if (trimmed.contains('/') || trimmed.length > 40) return null;
    for (final label in labels) {
      if (!trimmed.startsWith(label)) continue;
      final rest = trimmed.substring(label.length);
      // Must end there or continue with punctuation — otherwise "Слава" would
      // also match the first word of "Славою венчавшагося…".
      if (rest.isEmpty || RegExp(r'^[\s,.:;!]').hasMatch(rest)) return label;
    }
    return null;
  }

  static String _escape(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
}
