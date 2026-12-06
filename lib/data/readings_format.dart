import 'gospel_reading.dart';
import 'readings_labels_en.dart';
import 'readings_notes_en.dart';

/// Display-time rewriting of a day's readings HTML (the `gr{year}` cell) and of
/// a single reading's citation.
///
/// The stored HTML is Russian liturgical text: each reading is an anchor whose
/// `href` carries a structured citation (`…GospelReadingActivityHost?name=
/// Лк.,I:39-49,56`) and whose visible text is the Russian form
/// (`Лк., 4 зач., I, 39-49, 56.`). The `href` is what the router and
/// [GospelReading] parse, so it is never touched; only the visible text is
/// rewritten.
class ReadingsFormat {
  ReadingsFormat._();

  /// English book names indexed by Bible book id — aligned 1:1 with
  /// [GospelReading.bookShortNames]. They are the World English Bible's own
  /// names (`bible_book_en.name_book`), so a citation reads the same as the
  /// title of the reading page it opens; `test/readings_format_test.dart`
  /// checks them against the database.
  static const bookNamesEn = [
    '', 'Genesis', 'Exodus', 'Leviticus', 'Numbers', 'Deuteronomy', 'Joshua',
    'Judges', 'Ruth', '1 Samuel', '2 Samuel', '1 Kings', '2 Kings',
    '1 Chronicles', '2 Chronicles', 'Ezra', 'Nehemiah', 'Esther', 'Job',
    'Psalms', 'Proverbs', 'Ecclesiastes', 'Song of Solomon', 'Isaiah',
    'Jeremiah', 'Lamentations', 'Ezekiel', 'Daniel', 'Hosea', 'Joel', 'Amos',
    'Obadiah', 'Jonah', 'Micah', 'Nahum', 'Habakkuk', 'Zephaniah', 'Haggai',
    'Zechariah', 'Malachi', '1 Esdras', 'Tobit', 'Judith', 'Wisdom of Solomon',
    'Sirach', 'Letter of Jeremiah', 'Baruch', '1 Maccabees', '2 Maccabees',
    '3 Maccabees', '2 Esdras', 'Matthew', 'Mark', 'Luke', 'John', 'Acts',
    'James', '1 Peter', '2 Peter', '1 John', '2 John', '3 John', 'Jude',
    'Romans', '1 Corinthians', '2 Corinthians', 'Galatians', 'Ephesians',
    'Philippians', 'Colossians', '1 Thessalonians', '2 Thessalonians',
    '1 Timothy', '2 Timothy', 'Titus', 'Philemon', 'Hebrews',
  ];

  /// The readings HTML as the day view should show it in [lang] (an interface
  /// language code): the meal-rule line removed in every language, and in
  /// English each citation's visible text rewritten (see [citation]).
  static String forDisplay(String html, {required String lang}) {
    var out = stripMealRule(html);
    if (lang == 'en') out = localizeLabels(localizeCitations(out, lang: lang));
    return out;
  }

  static final _tagOrText = RegExp(r'<[^>]*>|[^<]+');

  /// Translates the short labels around the links into English (see
  /// [ReadingsLabelsEn]), line by line, outside the links only. A line that is
  /// not a known label — the longer rubric notes — stays Russian, and all
  /// markup and whitespace is kept as it was.
  static String localizeLabels(String html) {
    final out = StringBuffer();
    var inLink = false;
    for (final m in _tagOrText.allMatches(html)) {
      final token = m[0]!;
      if (token.startsWith('<')) {
        if (RegExp(r'^<a[\s>]', caseSensitive: false).hasMatch(token)) {
          inLink = true;
        } else if (RegExp(r'^</a\s*>', caseSensitive: false).hasMatch(token)) {
          inLink = false;
        }
        out.write(token);
      } else if (inLink) {
        out.write(token);
      } else {
        out.write(token.splitMapJoin(RegExp(r'\n'),
            onNonMatch: (piece) {
              final core = piece.trim();
              if (core.isEmpty) return piece;
              final en = ReadingsLabelsEn.translate(core) ?? readingsNotesEn[core];
              if (en == null) return piece;
              final start = piece.indexOf(core);
              return piece.substring(0, start) +
                  en +
                  piece.substring(start + core.length);
            }));
      }
    }
    return out.toString();
  }

  // «На трапезе разрешается рыба / вкушение рыбной икры / елей.» — one line,
  // sometimes last, sometimes followed by other notes. Only ever that phrase.
  static final _mealRule = RegExp(r'\n?[ \t]*На трапезе разрешается[^\n<]*');

  /// Removes the «На трапезе разрешается …» line. It repeats the day's meal
  /// rule, which the fast line already shows (and the original app does not
  /// print it under the readings). Nothing else is touched.
  static String stripMealRule(String html) =>
      html.replaceAll(_mealRule, '').trimRight();

  static final _readingLink = RegExp(
      r'(<a href="activity-run://GospelReadingActivityHost\?name=([^"]*)">)'
      r'(.*?)</a>',
      dotAll: true);

  /// Rewrites the visible text of every reading link into [lang], leaving the
  /// `href` (and everything outside the links) byte-for-byte. A link whose
  /// citation cannot be rendered keeps its Russian text — fail soft, never
  /// blank. A footnote star on the Russian text (`1-13*.`) is kept, and so is
  /// a trailing comma that continues the sentence; the closing period is
  /// dropped, as English calendars print references bare.
  static String localizeCitations(String html, {required String lang}) =>
      html.replaceAllMapped(_readingLink, (m) {
        final text = m[3]!;
        final local = citation(m[2]!, lang: lang);
        if (local == null) return m[0]!;
        final star = text.contains('*') ? '*' : '';
        final comma = text.trimRight().endsWith(',') ? ',' : '';
        return '${m[1]}$local$star$comma</a>';
      }).replaceAllMapped(_otherLink, (m) {
        // A plain Old Testament citation, else a translated article title
        // (the article it opens is still Russian).
        final local = lang == 'en'
            ? (_plainCitationEn(m[2]!) ?? readingsNotesEn[m[2]!.trim()])
            : null;
        return local == null ? m[0]! : '${m[1]}$local</a>';
      });

  // Every other link (description pages). Some carry a plain Old Testament
  // citation as their text — «Иер. 11:18–23; 12:1–5» — already in Arabic.
  static final _otherLink = RegExp(
      r'(<a href="activity-run://(?!GospelReadingActivityHost)[^"]*">)(.*?)</a>',
      dotAll: true);
  static final _plainCitation =
      RegExp(r'^([1-4]? ?[А-Яа-яЁё. ]+?)\.? +(\d[\d:–\-;, ]*\.?)$');

  /// Spellings the description links use that differ from
  /// [GospelReading.bookShortNames].
  static const _bookAliases = {'Ион': 'Иона'};

  /// «Иер. 11:18–23; 12:1–5» → «Jeremiah 11:18–23; 12:1–5», or null when the
  /// text is not a plain citation of a known book (a title stays Russian).
  static String? _plainCitationEn(String text) {
    final m = _plainCitation.firstMatch(text.trim());
    if (m == null) return null;
    final ru = m[1]!.trim();
    final id = GospelReading.bookIdFor(_bookAliases[ru] ?? ru);
    if (id <= 0 || id >= bookNamesEn.length) return null;
    return '${bookNamesEn[id]} ${m[2]}';
  }

  /// A structured citation as stored in a link (`Лк.,X:38-42;XI:27-28`)
  /// rendered for [lang]: in English `Luke 10:38-42; 11:27-28` — the full book
  /// name, Arabic chapter numbers, no pericope (зачало) number. Russian (and any
  /// other language) gets [name] back unchanged. Null when [name] does not
  /// parse, so callers can fall back to the Russian.
  static String? citation(String name, {required String lang}) {
    if (lang != 'en') return name;
    final cut = name.indexOf('.,');
    if (cut <= 0) return null;
    final bookId = GospelReading.bookIdFor(name.substring(0, cut));
    if (bookId <= 0 || bookId >= bookNamesEn.length) return null;
    final parts = <String>[];
    for (final part in name.substring(cut + 2).split(';')) {
      final p = _part(part.trim());
      if (p == null) return null;
      parts.add(p);
    }
    return '${bookNamesEn[bookId]} ${parts.join('; ')}';
  }

  static final _roman = RegExp(r'^[IVXLC]+$');

  /// `I:39-49,56` → `1:39-49, 56`; `X:23-XI:20` → `10:23-11:20`.
  static String? _part(String part) {
    final colon = part.indexOf(':');
    if (colon <= 0) return null;
    final chapter = _chapter(part.substring(0, colon));
    if (chapter == null) return null;
    final verses = part.substring(colon + 1);
    // A cross-chapter range carries a second roman chapter after the dash.
    final cross = RegExp(r'^(\d+)-([IVXLC]+):(\d+)$').firstMatch(verses);
    if (cross != null) {
      final end = _chapter(cross[2]!);
      if (end == null) return null;
      return '$chapter:${cross[1]}-$end:${cross[3]}';
    }
    if (!RegExp(r'^\d+(-\d+)?(,\d+(-\d+)?)*$').hasMatch(verses)) return null;
    return '$chapter:${verses.split(',').join(', ')}';
  }

  static int? _chapter(String roman) {
    final r = roman.trim();
    if (!_roman.hasMatch(r)) return null;
    final n = GospelReading.romanToArabic(r);
    return n > 0 ? n : null;
  }
}
