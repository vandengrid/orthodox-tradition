import 'package:sqflite/sqflite.dart';
import '../calendar/fast_degree.dart';
import '../calendar/fast_rule.dart';
import '../calendar/lectionary.dart';
import '../calendar/movable_calendar.dart';
import '../calendar/pascha.dart';
import '../calendar/readings_engine.dart';
import '../l10n/content_l10n.dart';
import 'database.dart';
import 'models.dart';

/// Data-access layer over the bundled SQLite database.
///
/// The original app precomputes per-day calendar content for the years
/// 2022–2026 (columns `p2022..p2026`, `r2022..r2026`, `gr2022..gr2026`,
/// `tf2022..tf2026` in `data_calendar`). Immovable saints/holidays
/// (`ru_*_holiday`, `tropari_kondaki_day`, `prayers_link`) are year-independent.
/// Outside that window the movable content (week, tone, fast, the Theophan
/// thought and the readings) is computed; only a few year-dependent extras still
/// clamp to the nearest available column.
class Repository {
  Repository._();
  static final Repository instance = Repository._();

  Database get _db => AppDatabase.instance.db;

  static const _minYear = 2022;
  static const _maxYear = 2026;

  /// Whether the DB has precomputed per-year columns for [year]. Inside the
  /// window the stored data is authoritative (it is the official published grid
  /// and the hand-checked readings); outside it we compute the movable content.
  bool _hasStoredYear(int year) => year >= _minYear && year <= _maxYear;

  int _yearColumn(int year) {
    if (year < _minYear) return _minYear;
    if (year > _maxYear) return _maxYear;
    return year;
  }

  // ---------------------------------------------------------------------------
  // Calendar day
  // ---------------------------------------------------------------------------

  /// [fastRule] is one of [FastRule.options]: which fasting practice the fast
  /// line and its tint follow (see [FastRule]).
  Future<DayInfo?> dayInfo(DateTime date,
      {String lang = 'ru', String fastRule = FastRule.mp}) async {
    final y = _yearColumn(date.year);
    final rows = await _db.query(
      'data_calendar',
      where: 'month = ? AND day = ?',
      whereArgs: [date.month, date.day],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    String s(String col) => (r[col] as String?) ?? '';
    // The fixed (year-independent) holiday lists carry an optional English
    // translation in a sibling `en_*_holiday` column. Fall back to the Russian
    // column **per cell** when the English is absent or empty ('#'), so a
    // partially-translated calendar degrades day-by-day rather than to a blank.
    // Missing columns (before the migration adds them) simply read as empty and
    // fall back too.
    String holiday(String base) {
      if (lang == 'en') {
        final en = s('en_$base').trim();
        if (en.isNotEmpty && en != '#') return en;
      }
      return s('ru_$base');
    }

    // Week & tone and the fast: the stored per-year column when the DB has one
    // (authoritative — the official grid, hand-checked), otherwise computed from
    // the movable cycle so the calendar never runs out. The Theophan thought and
    // the readings (tf/gr) follow the same policy, computed by Lectionary and
    // ReadingsEngine.
    // The DB marks Pascha day's week cell with the sentinel '#', so treat '#'
    // (and empty) as "no stored value" and fall through to the computed label —
    // otherwise the day view would literally render "#" on Pascha, the most
    // important day of the year.
    final stored = _hasStoredYear(date.year);
    // St Theophan's daily thought: the stored per-year column inside the window
    // (authoritative), else computed from the movable cycle so the calendar never
    // runs out (0 = none / an отступка day the computation abstains on). Note the
    // stored value can be a '#'-joined pair on a handful of winter отступка days
    // (upstream двоит the thought there); `int.tryParse` yields null → 0 for
    // those, so they show no thought in-window — deliberate and consistent with
    // the computed path, which abstains on exactly that winter window. Do not
    // "fix" it to pick one of the pair without confirming which upstream intends.
    final feofan = stored
        ? (int.tryParse(s('tf$y')) ?? 0)
        : (Lectionary.theophanId(date) ?? 0);
    final rRaw = s('r$y');
    final pRaw = s('p$y');
    final hasR = stored && rRaw.isNotEmpty && rRaw != '#';
    final hasP = stored && pRaw.isNotEmpty && pRaw != '#';
    // Russian is the source of truth. English renders the same movable content
    // in ROCOR usage: the week label is computed from the structured cycle for
    // every year (the stored RU string is messy hand-entered data, but the
    // computed RU matches it, so the English of the computation is faithful); the
    // fast is translated from the effective RU string, keeping the meal degree
    // the stored grid supplies.
    final ruWeek = hasR ? rRaw : MovableCalendar.weekLabel(date);
    final ruFast = hasP
        ? FastRule.resolve(fastRule, pRaw, s('p${y}_info'), date)
        : MovableCalendar.fastLabel(date);
    final week = lang == 'en' ? MovableCalendar.weekLabel(date, lang: 'en') : ruWeek;
    // Lay display: drop the monastic сухоядение floor from the shown string (the
    // parsed degree below still comes from the original, so the tint is unchanged).
    // Under the Typikon rule the reader asked for the Typikon itself, so its
    // сухоядение stays in the text.
    final ruFastShown = fastRule == FastRule.typikon
        ? ruFast
        : MovableCalendar.layFast(ruFast);
    final fast = lang == 'en'
        ? MovableCalendar.translateFast(ruFastShown)
        : ruFastShown;
    final fastInfo = hasP ? s('p${y}_info') : MovableCalendar.computedNote;

    // Movable Great Feasts (Pascha, Palm Sunday, Ascension, Pentecost) fall on a
    // different date each year, so they live in NO (month, day) column — not even
    // in the stored window. Inject today's, if any, as the leading great-feast
    // commemoration, formatted like a stored great feast (red, bold, "• (+)") and
    // localized. This is the single place that makes the feast a first-class
    // commemoration for the day view's saints card AND the month grid (both read
    // `greatHoliday`); without it Pascha shows only in the computed week line.
    var greatCol = holiday('great_holiday');
    for (final e in Pascha.movableGreatFeasts(date.year).entries) {
      if (e.value.month == date.month && e.value.day == date.day) {
        final name = ContentL10n(lang).tr(e.key).toUpperCase();
        final line =
            '<b><FONT COLOR=RED>• (+)</FONT> <FONT COLOR=RED>$name</FONT></b>';
        final existing = greatCol.trim();
        final hadGreat = existing.isNotEmpty && existing != '#' && existing != '0';
        greatCol = hadGreat ? '$line\r\n$greatCol' : line;
        break;
      }
    }
    return DayInfo(
      month: date.month,
      day: date.day,
      year: date.year,
      week: week,
      fast: fast,
      fastInfo: fastInfo,
      fastDegree: parseFast(ruFast).degree,
      greatHoliday: greatCol,
      bigHoliday: holiday('big_holiday'),
      holiday: holiday('holiday'),
      iconHoliday: holiday('icon_holiday'),
      bigHolidayRu: s('ru_big_holiday'),
      holidayRu: s('ru_holiday'),
      iconHolidayRu: s('ru_icon_holiday'),
      // Readings: the stored column inside the window (authoritative), else the
      // computed readings — never a clamped neighbour year, whose readings are
      // wrong for this date (they follow Pascha, so nearly every day differs
      // from year to year).
      readings: stored
          ? s('gr$y')
          : (await ReadingsEngine.load()).html(date),
      tropariaKondakia: s('tropari_kondaki_day'),
      prayersLink: s('prayers_link'),
      feofanId: feofan,
    );
  }

  /// Holidays for an entire month, for the month-grid view.
  /// Returns map of day-of-month -> highest holiday level present
  /// (2 = great, 1 = big, -1 = none). Level 0 is never produced.
  ///
  /// KNOWN ISSUE — level 1 is over-broad and the month grid therefore does not
  /// draw it. `ru_big_holiday` is not a rank flag; it holds the day's general
  /// saints list, so "non-empty" is true for 351 of the 366 rows (only 29
  /// February is empty in both columns). The actual rank is encoded *inside* the
  /// column, by the Typikon sigils (`(+)` great, `+` полиелей/бдение, `(:·`
  /// славословие) and by the red-and-bold spans, which together mark roughly 154
  /// days. Deriving level 1 from those would make the tier meaningful; until
  /// then callers should treat level 1 as "has a saints list", not as a feast
  /// rank.
  ///
  /// Level 2 is selective and correct: the 14 immovable great feasts from
  /// `ru_great_holiday`, plus the movable ones computed from Pascha for [year]
  /// (the table has no year column, so it cannot hold those).
  Future<Map<int, int>> monthHolidayLevels(int year, int month) async {
    final rows = await _db.query(
      'data_calendar',
      columns: ['day', 'ru_great_holiday', 'ru_big_holiday'],
      where: 'month = ?',
      whereArgs: [month],
    );
    final out = <int, int>{};
    for (final r in rows) {
      final day = r['day'] as int;
      final great = ((r['ru_great_holiday'] as String?) ?? '#').trim();
      final big = ((r['ru_big_holiday'] as String?) ?? '#').trim();
      int level = -1;
      if (great.isNotEmpty && great != '#') {
        level = 2;
      } else if (big.isNotEmpty && big != '#') {
        level = 1;
      }
      out[day] = level;
    }

    // The table is keyed on (month, day) with no year, so it holds only the
    // immovable great feasts. Without this, Pascha and the three movable feasts
    // of the Twelve rank as ordinary days — the calendar would show nothing at
    // all on Easter Sunday.
    Pascha.movableGreatFeasts(year).values
        .where((d) => d.month == month)
        .forEach((d) => out[d.day] = 2);

    return out;
  }

  /// A [MonthCell] for every day of [month] in [year], for the month view.
  ///
  /// Combines the great-feast rank (incl. movable feasts), the fast (the RU meal
  /// degree, language-independent), and per-day the primary commemoration and the
  /// week/tone line in [lang]. One [dayInfo] per day plus the two batch queries;
  /// loaded once per month by the view.
  Future<List<MonthCell>> monthCells(int year, int month,
      {String lang = 'ru', String fastRule = FastRule.mp}) async {
    final levels = await monthHolidayLevels(year, month);
    final fasts = await monthFasts(year, month, fastRule: fastRule);
    final days = DateTime(year, month + 1, 0).day;
    final out = <MonthCell>[];
    for (var d = 1; d <= days; d++) {
      final date = DateTime(year, month, d);
      final info = await dayInfo(date, lang: lang, fastRule: fastRule);
      final isGreat = (levels[d] ?? -1) == 2;
      final isSunday = date.weekday == DateTime.sunday;
      // Great feast first, then the day's saints; the view reduces it to a
      // single name. Movable great feasts (Pascha, Ascension…) are not in the
      // columns — the view names those from the week line / feast lookup.
      final feast = info == null
          ? ''
          : (info.greatClean.isNotEmpty
              ? info.greatClean
              : (info.bigClean.isNotEmpty ? info.bigClean : info.holidayClean));
      out.add(MonthCell(
        day: d,
        isGreat: isGreat,
        isSunday: isSunday,
        feastHtml: feast,
        week: info?.week ?? '',
        fast: fasts[d] ?? DayFast.empty,
      ));
    }
    return out;
  }

  /// The fast for every day of [month] in [year], keyed by day-of-month.
  ///
  /// Read from the same per-year `p{year}` column the day view shows, so the grid
  /// and the day header can never disagree. For years outside the stored window
  /// the season is computed from the movable cycle (matching [dayInfo]); the
  /// computed value carries the season but no meal degree, so the grid draws the
  /// generic fast bar (see [MovableCalendar]). [fastRule] picks the practice, as
  /// in [dayInfo].
  Future<Map<int, DayFast>> monthFasts(int year, int month,
      {String fastRule = FastRule.mp}) async {
    if (!_hasStoredYear(year)) {
      final days = DateTime(year, month + 1, 0).day; // last day of month
      return {
        for (var day = 1; day <= days; day++)
          day: parseFast(MovableCalendar.fastLabel(DateTime(year, month, day))),
      };
    }
    final y = _yearColumn(year);
    final rows = await _db.query(
      'data_calendar',
      columns: ['day', 'p$y', 'p${y}_info'],
      where: 'month = ?',
      whereArgs: [month],
    );
    return {
      for (final r in rows)
        r['day'] as int: parseFast(_storedFast(
            (r['p$y'] as String?) ?? '',
            (r['p${y}_info'] as String?) ?? '',
            fastRule,
            DateTime(year, month, r['day'] as int))),
    };
  }

  /// A stored grid cell under [fastRule]; an empty or '#' cell stays as is.
  static String _storedFast(
          String stored, String info, String fastRule, DateTime date) =>
      (stored.isEmpty || stored == '#')
          ? stored
          : FastRule.resolve(fastRule, stored, info, date);

  // ---------------------------------------------------------------------------
  // Prayers (Молитвослов)
  // ---------------------------------------------------------------------------

  /// language: 'ru' | 'cs' | 'en'; kind: 'pr' (правила) or 'ak' (акафисты).
  ///
  /// Prayers are keyed by a universal [NamedRow.uid] — a UUID generated on the
  /// Russian etalon and **reused by every language**, so the same prayer has one
  /// id everywhere. Sections likewise share a `section_uid`, with a localized
  /// name per language in `prayer_sections`. A language shows only the sections
  /// and prayers it actually has (Church Slavonic and English are partial sets),
  /// with **no** cross-language fallback in the list. An English row carries its
  /// source / licence in [NamedRow.raw]; see [_prayerRow].
  Future<List<NamedRow>> prayerGroups(String language, String kind) async {
    // Only the sections this language actually has: prayer_sections holds one
    // row per (section, language) that contains a prayer, in canonical order.
    final rows = await _db.query('prayer_sections',
        where: 'lang = ? AND kind = ?',
        whereArgs: [language, kind],
        orderBy: 'sort');
    return rows
        .map((r) => NamedRow(r['sort'] as int, r['name'] as String,
            uid: r['section_uid'] as String))
        .toList();
  }

  Future<List<NamedRow>> prayersInGroup(
      String language, String kind, String sectionUid) async {
    final rows = await _db.query(
      'prayers_${language}_$kind',
      where: 'section_uid = ?',
      whereArgs: [sectionUid],
      orderBy: 'sort',
    );
    return rows.map(_prayerRow).toList();
  }

  /// A prayer by its universal [uid] (used by in-content links, which now carry
  /// a uid). Tries [language] first, then falls back to Russian, so a link opens
  /// in the reader's chosen prayers language when we have it and Russian if not.
  Future<NamedRow?> prayerByUid(String language, String kind, String uid) async {
    for (final lang in <String>{language, 'ru'}) {
      final rows = await _db.query('prayers_${lang}_$kind',
          where: 'uid = ?', whereArgs: [uid], limit: 1);
      if (rows.isNotEmpty) {
        final row = _prayerRow(rows.first);
        // Record which language actually resolved, so a caller can set the
        // Church Slavonic font only when the shown text is really cs.
        return NamedRow(row.id, row.name,
            text: row.text, uid: row.uid, raw: {...row.raw, 'lang': lang});
      }
    }
    return null;
  }

  /// Which languages actually have the prayer with this [uid] — for the reader's
  /// per-prayer language switch. Order: ru, cs, en, jv (only those present).
  Future<List<String>> prayerLanguages(String kind, String uid) async {
    final out = <String>[];
    for (final lang in const ['ru', 'cs', 'en', 'jv']) {
      final rows = await _db.query('prayers_${lang}_$kind',
          columns: ['uid'], where: 'uid = ?', whereArgs: [uid], limit: 1);
      if (rows.isNotEmpty) out.add(lang);
    }
    return out;
  }

  /// Maps a prayer row to a [NamedRow], attaching source / licence provenance
  /// when the row carries it (the `prayers_en_*` rows do; `ru`/`cs` do not).
  NamedRow _prayerRow(Map<String, Object?> r) {
    final src = r['src_name'];
    return NamedRow(
      (r['sort'] as int?) ?? 0,
      (r['name_prayers'] as String?) ?? '',
      text: r['text_prayers'] as String?,
      uid: r['uid'] as String?,
      raw: src is String && src.isNotEmpty
          ? {
              'is_en': true,
              'src_name': src,
              'src_url': r['src_url'],
              'src_license': r['src_license'],
              'src_license_url': r['src_license_url'],
              'src_note': r['src_note'],
            }
          : const {},
    );
  }

  Future<NamedRow?> postById(String table, int id) async {
    final rows =
        await _db.query(table, where: '_id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    final r = rows.first;
    final name = (r['name_post'] as String?) ?? '';
    final text = (r['description'] as String?) ?? (r['other_description'] as String?);
    return NamedRow(r['_id'] as int, name, text: text);
  }

  Future<List<NamedRow>> prayerSearch(
      String language, String kind, String query) async {
    final rows = await _db.query(
      'prayers_${language}_$kind',
      where: 'name_prayers GLOB ?',
      whereArgs: [caseInsensitiveGlob(query) ?? '*'],
      orderBy: 'sort',
      limit: 200,
    );
    return rows.map(_prayerRow).toList();
  }

  // Troparia & kontakia of the day (by weekday).
  Future<List<NamedRow>> tropariaDaySedmits() async {
    final rows = await _db.query('tropari_kondaki_day_sedmits', orderBy: '_id');
    return rows
        .map((r) => NamedRow(r['_id'] as int, r['name'] as String,
            text: r['text'] as String?))
        .toList();
  }

  // ---------------------------------------------------------------------------
  // Bible (Библия)
  // ---------------------------------------------------------------------------

  /// The table pair for a Bible translation. `synodal` reads the Russian
  /// `bible` / `bible_book`; `brenton_kjv` reads `bible_bk` / `bible_book_bk`
  /// (Brenton's Septuagint Old Testament + the King James New Testament);
  /// `web` reads `bible_en` / `bible_book_en` (the World English Bible). An
  /// unknown value falls back to the Synodal tables — the DB content stays
  /// legible rather than empty.
  static const _bibleTables = {
    'brenton_kjv': ('bible_bk', 'bible_book_bk'),
    'web': ('bible_en', 'bible_book_en'),
  };
  (String, String) _bibleTablesFor(String translation) =>
      _bibleTables[translation] ?? ('bible', 'bible_book');

  /// Books the Synodal does not carry, keyed by id, with the id of the book
  /// they are listed after. Their ids (78, 79) only follow Revelation so that
  /// the Synodal ids stay shared across translations; in the list the Prayer of
  /// Manasseh follows 2 Chronicles (the Synodal prints it at the end of
  /// 2 Chronicles 36) and 4 Maccabees follows 3 Maccabees (as in the Greek
  /// Bible).
  static const _bibleListedAfter = {78: 14, 79: 49};

  /// The position of a book in the list: its id, or just after the book it is
  /// listed after.
  static double bibleBookPosition(int id) {
    final after = _bibleListedAfter[id];
    return after == null ? id.toDouble() : after + 0.5;
  }

  Future<List<NamedRow>> bibleBooks({String translation = 'synodal'}) async {
    final (books, _) = _bibleTablesFor(translation);
    final rows = await _db.query(books, orderBy: '_id');
    return rows
        .map((r) => NamedRow(r['_id'] as int, r['name_book'] as String))
        .toList()
      ..sort((a, b) =>
          bibleBookPosition(a.id).compareTo(bibleBookPosition(b.id)));
  }

  Future<List<NamedRow>> bibleChapters(int bookId,
      {String translation = 'synodal'}) async {
    final (_, chapters) = _bibleTablesFor(translation);
    final rows = await _db.query(chapters,
        where: 'id_bible = ?', whereArgs: [bookId], orderBy: 'chapter_id');
    return rows
        .map((r) => NamedRow(r['_id'] as int, r['chapter_name'] as String,
            text: r['chapter_text'] as String?,
            raw: {'chapter_id': r['chapter_id']}))
        .toList();
  }

  Future<String?> bibleChapterText(int bookId, int chapterId,
      {String translation = 'synodal'}) async {
    final (_, chapters) = _bibleTablesFor(translation);
    final rows = await _db.query(chapters,
        columns: ['chapter_text'],
        where: 'id_bible = ? AND chapter_id = ?',
        whereArgs: [bookId, chapterId],
        limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['chapter_text'] as String?;
  }

  Future<String?> bibleBookName(int bookId,
      {String translation = 'synodal'}) async {
    final (books, _) = _bibleTablesFor(translation);
    final rows = await _db.query(books,
        columns: ['name_book'], where: '_id = ?', whereArgs: [bookId], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['name_book'] as String?;
  }

  /// The Bible translations offered, in reader order (Russian first).
  static const bibleTranslations = ['synodal', 'brenton_kjv', 'web'];

  /// Which Bible translations carry the book with this [bookId] — for the
  /// reader's per-book translation switch. Both English Bibles are arranged so
  /// each of the Synodal's books shares its id (a 1:1 map), so a shared book
  /// resolves in all three; the two English-only books (Prayer of Manasseh,
  /// 4 Maccabees) resolve in the English ones alone.
  Future<List<String>> bibleTranslationsForBook(int bookId) async {
    final out = <String>[];
    for (final t in bibleTranslations) {
      if (await bibleBookName(bookId, translation: t) != null) out.add(t);
    }
    return out;
  }

  Future<List<NamedRow>> bibleSearch(String query) async {
    final rows = await _db.rawQuery(
      'SELECT bb._id, bb.id_bible, bb.chapter_id, bb.chapter_name, b.name_book '
      'FROM bible_book bb JOIN bible b ON b._id = bb.id_bible '
      'WHERE bb.chapter_text GLOB ? LIMIT 300',
      [caseInsensitiveGlob(query) ?? '*'],
    );
    return rows
        .map((r) => NamedRow(
              r['id_bible'] as int,
              '${r['name_book']} — ${r['chapter_name']}',
              raw: {'chapter_id': r['chapter_id']},
            ))
        .toList();
  }

  // ---------------------------------------------------------------------------
  // Descriptions (saints' lives, holidays, fasts)
  // ---------------------------------------------------------------------------

  /// A saint's life / icon history in [lang], falling back to the Russian
  /// original when that entry has no translation in [lang].
  ///
  /// Translations live in `description_holiday_l10n`, one row per `(_id, lang)`
  /// (see docs/translation/README.md); the Russian stays in
  /// `description_holiday`. [NamedRow.raw] carries the resolved `lang`, the
  /// Russian `link_source`, and — for a translated row — its provenance
  /// (`src_name`, `src_url`, `src_license`, `src_license_url`, `src_note`), the
  /// same keys a prayer row carries, so [prayerSource] reads either.
  Future<NamedRow?> holidayDescription(int id, {String lang = 'ru'}) async {
    final row = await _holidayDescription(id, lang);
    if (row == null) return null;
    // A validated correction of a mistake in the Russian source carries a note
    // per language (content_corrections), shown in the info panel.
    final note = await _db.query('content_corrections',
        columns: ['note'],
        where: "tbl = 'description_holiday' AND _id = ? AND lang = ?",
        whereArgs: [id, row.raw['lang']],
        limit: 1);
    if (note.isEmpty) return row;
    return NamedRow(row.id, row.name,
        text: row.text,
        raw: {...row.raw, 'correction_note': note.first['note']});
  }

  Future<NamedRow?> _holidayDescription(int id, String lang) async {
    final rows = await _db.query('description_holiday',
        where: '_id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    final r = rows.first;
    if (lang != 'ru') {
      final t = await _db.query('description_holiday_l10n',
          where: '_id = ? AND lang = ?', whereArgs: [id, lang], limit: 1);
      if (t.isNotEmpty) {
        final l = t.first;
        return NamedRow(id, l['name'] as String,
            text: l['holiday_description'] as String?,
            raw: {
              'name_title': l['name_title'],
              'link_source': r['link_source'],
              'lang': lang,
              'src_name': l['src_name'],
              'src_url': l['src_url'],
              'src_license': l['src_license'],
              'src_license_url': l['src_license_url'],
              'src_note': l['src_note'],
              'ai_translation': l['ai_translation'],
            });
      }
    }
    // A Russian text replaced from another source (content/replacements) carries
    // that source's own credit and terms (content_sources); every other Russian
    // row is credited to the site in its link_source.
    final src = await _db.query('content_sources',
        where: "tbl = 'description_holiday' AND _id = ? AND lang = 'ru'",
        whereArgs: [id],
        limit: 1);
    return NamedRow(r['_id'] as int, r['name'] as String,
        text: r['holiday_description'] as String?,
        raw: {
          'name_title': r['name_title'],
          'link_source': r['link_source'],
          'lang': 'ru',
          if (src.isNotEmpty) ...{
            'src_name': src.first['src_name'],
            'src_url': src.first['src_url'],
            'src_license': src.first['src_license'],
            'src_license_url': src.first['src_license_url'],
            'src_note': src.first['src_note'],
            'ai_translation': src.first['ai_translation'],
          },
        });
  }

  /// The languages [id]'s description can be read in: Russian (always) first,
  /// then every translation, for the reader's language switch.
  Future<List<String>> holidayDescriptionLanguages(int id) async {
    final rows = await _db.query('description_holiday_l10n',
        columns: ['lang'], where: '_id = ?', whereArgs: [id], orderBy: 'lang');
    return ['ru', ...rows.map((r) => r['lang'] as String)];
  }

  Future<NamedRow?> otherDescription(int id) async {
    final rows = await _db.query('description_other',
        where: '_id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    final r = rows.first;
    return NamedRow(r['_id'] as int, '',
        text: r['other_description'] as String?);
  }

  /// A case-insensitive `GLOB` pattern matching [query] anywhere in a value.
  ///
  /// SQLite's `LIKE` — and its `lower()` — fold only ASCII, so `WHERE name LIKE
  /// '%ксения%'` matched one row where `'%Ксения%'` matched three: finding a saint
  /// depended on capitalising the way the data happens to. `GLOB` is
  /// case-sensitive too, but it supports character classes, so spelling each
  /// letter as `[Кк]` gives a genuinely case-insensitive match — and unlike
  /// folding in Dart it still runs inside SQLite, which matters for
  /// [bibleSearch], where the searched column is the entire Bible text.
  ///
  /// Returns `null` for a blank query, so callers can tell "match everything"
  /// from "match nothing".
  static String? caseInsensitiveGlob(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return null;
    final buffer = StringBuffer('*');
    for (final rune in trimmed.runes) {
      final ch = String.fromCharCode(rune);
      final upper = ch.toUpperCase();
      final lower = ch.toLowerCase();
      if (upper != lower && upper.length == 1 && lower.length == 1) {
        buffer.write('[$upper$lower]');
      } else if (ch == '*' || ch == '?' || ch == '[' || ch == ']') {
        // GLOB metacharacters: a one-element class matches them literally.
        buffer.write('[$ch]');
      } else {
        buffer.write(ch);
      }
    }
    buffer.write('*');
    return buffer.toString();
  }

  /// The Menologion rows with each entry's name and category in [lang] where a
  /// translation exists, Russian otherwise — a partly translated language never
  /// hides an entry. Ordered translated entries first, then the rest, each by
  /// name (for Russian nothing is "translated", so it is simply by name).
  static const _saintsSelect =
      'SELECT d._id AS _id, COALESCE(t.name, d.name) AS name, '
      '       COALESCE(t.name_title, d.name_title) AS name_title '
      'FROM description_holiday d '
      'LEFT JOIN description_holiday_l10n t ON t._id = d._id AND t.lang = ? ';

  /// Menologion / saints search, over the name and the subtitle line — in
  /// [lang] and in the Russian original, so a reader may search either way.
  Future<List<NamedRow>> saintsSearch(String query,
      {int limit = 400, String lang = 'ru'}) async {
    final glob = caseInsensitiveGlob(query);
    if (glob == null) return allSaints(lang: lang);

    final rows = await _db.rawQuery(
      '$_saintsSelect'
      'WHERE d.name GLOB ? OR d.name_title GLOB ? '
      '   OR t.name GLOB ? OR t.name_title GLOB ? '
      'ORDER BY (t._id IS NULL), 2, 1 LIMIT ?',
      [lang, glob, glob, glob, glob, limit],
    );
    return rows
        .map((r) => NamedRow(r['_id'] as int, r['name'] as String,
            raw: {'name_title': r['name_title']}))
        .toList();
  }

  /// Молитвослов search across both prayers and akathists in [language].
  ///
  /// Each hit carries its universal `uid`, its `kind` ('pr' / 'ak'), and its
  /// localized `name_group` in [NamedRow.raw], so the caller can show where it
  /// came from and open it by uid.
  Future<List<NamedRow>> prayersSearch(String language, String query,
      {int limit = 300}) async {
    final glob = caseInsensitiveGlob(query);
    if (glob == null) return const [];

    final out = <NamedRow>[];
    for (final kind in const ['pr', 'ak']) {
      if (out.length >= limit) break;
      // Join the section name for this language so the hit shows its group.
      final rows = await _db.rawQuery(
        'SELECT p.uid AS uid, p.sort AS sort, p.name_prayers AS name_prayers, '
        '       p.src_name AS src_name, p.src_url AS src_url, '
        '       p.src_license AS src_license, p.src_license_url AS src_license_url, '
        '       s.name AS name_group '
        'FROM prayers_${language}_$kind p '
        'LEFT JOIN prayer_sections s '
        '  ON s.section_uid = p.section_uid AND s.lang = ? AND s.kind = ? '
        'WHERE p.name_prayers GLOB ? ORDER BY p.sort LIMIT ${limit - out.length}',
        [language, kind, glob],
      );
      out.addAll(rows.map((r) {
        final row = _prayerRow(r);
        return NamedRow(row.id, row.name,
            uid: row.uid,
            raw: {...row.raw, 'kind': kind, 'name_group': r['name_group']});
      }));
    }
    return out;
  }

  /// The whole Menologion (every entry; a negative [limit] means no limit —
  /// ~3,700 short rows, which the list builds lazily).
  Future<List<NamedRow>> allSaints(
      {int limit = -1, int offset = 0, String lang = 'ru'}) async {
    final rows = await _db.rawQuery(
        '${_saintsSelect}ORDER BY (t._id IS NULL), 2, 1 LIMIT ? OFFSET ?',
        [lang, limit, offset]);
    return rows
        .map((r) => NamedRow(r['_id'] as int, r['name'] as String,
            raw: {'name_title': r['name_title']}))
        .toList();
  }

  // ---------------------------------------------------------------------------
  // Feofan's thoughts & Optina elders' citations
  // ---------------------------------------------------------------------------

  Future<NamedRow?> feofan(int id) async {
    final rows = await _db.query('think_feofan',
        where: '_id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    final r = rows.first;
    return NamedRow(r['_id'] as int, (r['name_weeks'] as String?) ?? '',
        text: r['thinks_text'] as String?);
  }

  /// One Оптинские старцы saying for [date].
  ///
  /// The original app shows a saying on the day page and picks it with
  /// `new Random(System.currentTimeMillis())` — so it is *not* tied to the date;
  /// it changes on every rebuild of the page. Keying it to the date instead keeps
  /// it stable while the day is open (and while the theme is toggled, and after a
  /// window resize), and still gives a different saying each day. Deliberate
  /// divergence, for a screen you might read for a while.
  ///
  /// Upstream also hardcodes `nextInt(903) + 1`, which can never return the last
  /// row; the id range is read here instead.
  Future<NamedRow?> citationForDate(DateTime date) async {
    final bounds = await _db.rawQuery(
        'SELECT MIN(_id) AS lo, MAX(_id) AS hi FROM citations');
    final lo = bounds.first['lo'] as int?;
    final hi = bounds.first['hi'] as int?;
    if (lo == null || hi == null || hi < lo) return null;

    final span = hi - lo + 1;
    final dayNumber =
        DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
            Duration.millisecondsPerDay;
    final id = lo + (dayNumber % span);

    final rows = await _db
        .query('citations', where: '_id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return NamedRow(rows.first['_id'] as int, 'Изречения Оптинских старцев',
        text: rows.first['text'] as String?);
  }

  Future<List<NamedRow>> citations() async {
    final rows = await _db.query('citations', orderBy: '_id');
    return rows
        .map((r) => NamedRow(r['_id'] as int, '', text: r['text'] as String?))
        .toList();
  }

  // ---------------------------------------------------------------------------
  // Reference dictionary (Справочник)
  // ---------------------------------------------------------------------------

  Future<List<NamedRow>> dictionaryTerms() async {
    final rows = await _db.query('termin_description', orderBy: 'name');
    return rows
        .map((r) => NamedRow(r['_id'] as int, r['name'] as String,
            text: r['description'] as String?))
        .toList();
  }

  Future<List<NamedRow>> dictionarySearch(String query) async {
    final rows = await _db.query('termin_description',
        where: 'name GLOB ?',
        whereArgs: [caseInsensitiveGlob(query) ?? '*'],
        orderBy: 'name');
    return rows
        .map((r) => NamedRow(r['_id'] as int, r['name'] as String,
            text: r['description'] as String?))
        .toList();
  }

  // ---------------------------------------------------------------------------
  // Fasts (Посты) & remembrance days (Дни поминовения)
  // ---------------------------------------------------------------------------

  Future<List<NamedRow>> multidayPosts() async {
    final rows = await _db.query('multiday_post_years', orderBy: '_id');
    return rows
        .map((r) => NamedRow(r['_id'] as int, r['name_post'] as String,
            text: r['description'] as String?))
        .toList();
  }

  Future<List<NamedRow>> onedayPosts() async {
    final rows = await _db.query('oneday_post_years', orderBy: '_id');
    return rows
        .map((r) => NamedRow(r['_id'] as int, r['name_post'] as String,
            text: r['description'] as String?))
        .toList();
  }

  Future<List<NamedRow>> sedmitsaPosts() async {
    final rows = await _db.query('sedmitsa_post_years', orderBy: '_id');
    return rows
        .map((r) => NamedRow(r['_id'] as int, r['name_post'] as String,
            text: r['description'] as String?))
        .toList();
  }
}
