import '../calendar/fast_degree.dart';

/// Aggregated content for a single calendar day.
class DayInfo {
  final int month; // 1-12
  final int day; // 1-31
  final int year;

  /// Week & tone line, e.g. "Седмица 28-я по Пятидесятнице. Глас 2-й".
  final String week;

  /// Fast / meal description for the day.
  final String fast;
  final String fastInfo;

  /// The day's fast strictness, parsed from the language-independent RU source
  /// (the same value the month grid tints by), so the day header can carry the
  /// matching soft off-pink background on a fast day.
  final FastDegree fastDegree;

  /// Holiday lines (HTML). '#' in the source means "none".
  final String greatHoliday;
  final String bigHoliday;
  final String holiday;
  final String iconHoliday;

  /// The raw Russian holiday columns, regardless of interface language. The
  /// daily-icon selection reads these so it works off the language-independent
  /// activity ids and the Russian rank abbreviations even in English.
  final String bigHolidayRu;
  final String holidayRu;
  final String iconHolidayRu;

  /// Gospel & Apostle readings (HTML with activity-run:// links).
  final String readings;

  /// Troparia & kontakia of the day (HTML).
  final String tropariaKondakia;

  /// Prayers links (HTML with activity-run:// links).
  final String prayersLink;

  /// Reference id into think_feofan (0 = none).
  final int feofanId;

  DayInfo({
    required this.month,
    required this.day,
    required this.year,
    required this.week,
    required this.fast,
    required this.fastInfo,
    this.fastDegree = FastDegree.none,
    required this.greatHoliday,
    required this.bigHoliday,
    required this.holiday,
    required this.iconHoliday,
    this.bigHolidayRu = '',
    this.holidayRu = '',
    this.iconHolidayRu = '',
    required this.readings,
    required this.tropariaKondakia,
    required this.prayersLink,
    required this.feofanId,
  });

  static String _clean(String? v) {
    if (v == null) return '';
    final t = v.trim();
    if (t == '#' || t == '0') return '';
    return t;
  }

  bool get hasGreat => _clean(greatHoliday).isNotEmpty;
  bool get hasBig => _clean(bigHoliday).isNotEmpty;
  bool get hasHoliday => _clean(holiday).isNotEmpty;
  bool get hasIcon => _clean(iconHoliday).isNotEmpty;
  bool get hasReadings => _clean(readings).isNotEmpty;
  bool get hasTropariaKondakia => _clean(tropariaKondakia).isNotEmpty;
  bool get hasPrayers => _clean(prayersLink).isNotEmpty;

  String get greatClean => _clean(greatHoliday);
  String get bigClean => _clean(bigHoliday);
  String get holidayClean => _clean(holiday);
  String get iconClean => _clean(iconHoliday);
  String get readingsClean => _clean(readings);
  String get tropariaClean => _clean(tropariaKondakia);
  String get prayersClean => _clean(prayersLink);
}

/// One day's summary for the month view: the primary commemoration (as raw
/// HTML, so the view can pick a plain-text or styled rendering), whether it is a
/// great feast or a Sunday, the fast, and the week/tone line (for Sundays).
class MonthCell {
  final int day; // 1-31
  final bool isGreat;
  final bool isSunday;

  /// The day's primary commemoration list (HTML). Great feast if present, else
  /// the day's saints. Empty ('') when the day has none in the columns.
  final String feastHtml;

  /// Week + tone line (e.g. "15th Sunday after Pentecost. Tone 6"); shown for
  /// Sundays and great feasts.
  final String week;

  final DayFast fast;

  const MonthCell({
    required this.day,
    required this.isGreat,
    required this.isSunday,
    required this.feastHtml,
    required this.week,
    required this.fast,
  });
}

/// A named row used throughout list screens (groups, prayers, books, terms…).
///
/// [id] is the integer key most tables use. Prayers and prayer sections are keyed
/// by a universal [uid] (a UUID shared across languages) instead; for those rows
/// [id] carries only the display sort order and [uid] is the real identity.
class NamedRow {
  final int id;
  final String name;
  final String? text;
  final String? uid;
  final Map<String, Object?> raw;
  NamedRow(this.id, this.name, {this.text, this.uid, this.raw = const {}});
}
