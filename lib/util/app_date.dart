import 'package:flutter/widgets.dart';

import 'ru_date.dart';

/// Locale-aware calendar formatting.
///
/// The Russian branch delegates to [RuDate] so its output stays byte-for-byte
/// what it always was; the English branch adds Gregorian month and weekday
/// names. Content in the bundled database (saint and feast names) is Russian
/// regardless — only the *formatting* of dates follows the interface language.
class AppDate {
  /// Whether to format in English; otherwise Russian.
  final bool en;

  const AppDate(this.en);

  /// Reads the ambient interface locale.
  factory AppDate.of(BuildContext context) =>
      AppDate(Localizations.localeOf(context).languageCode == 'en');

  static const _monthsEn = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  static const _monthsAbbrevEn = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  // DateTime.weekday: Mon=1 .. Sun=7
  static const _weekdayLongEn = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday',
    'Friday', 'Saturday', 'Sunday',
  ];

  static const _weekdayShortEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  /// Monday-first short weekday headers for the month grid.
  List<String> get weekdayShort => en ? _weekdayShortEn : RuDate.weekdayShort;

  /// Full weekday name, e.g. "Среда" / "Wednesday".
  String weekday(DateTime d) =>
      en ? _weekdayLongEn[d.weekday - 1] : RuDate.weekday(d);

  /// Upper-case weekday name, e.g. "СРЕДА" / "WEDNESDAY".
  String weekdayCaps(DateTime d) =>
      en ? _weekdayLongEn[d.weekday - 1].toUpperCase() : RuDate.weekdayCaps(d);

  /// Nominative month name, e.g. "Май" / "May".
  String monthName(int month) =>
      en ? _monthsEn[month - 1] : RuDate.monthName(month);

  /// Three-letter month abbreviation for the compact date column, e.g.
  /// "апр" / "Apr". The Russian form is the genitive stem, as before.
  String monthAbbrev(int month) => en
      ? _monthsAbbrevEn[month - 1]
      : RuDate.monthsGenitive[month - 1].substring(0, 3);

  /// "28 мая 2026" / "28 May 2026".
  String full(DateTime d) => en
      ? '${d.day} ${_monthsEn[d.month - 1]} ${d.year}'
      : RuDate.full(d);

  /// Old-style (Julian) date: new style minus 13 days.
  /// "15 мая (ст. ст.)" / "15 May (O.S.)".
  String oldStyle(DateTime d) {
    if (!en) return RuDate.oldStyle(d);
    final o = d.subtract(const Duration(days: 13));
    return '${o.day} ${_monthsEn[o.month - 1]} (O.S.)';
  }

  /// Day and month without the year, e.g. "20 апреля" / "20 April" — used for
  /// the Pascha line.
  String dayMonth(DateTime d) => en
      ? '${d.day} ${_monthsEn[d.month - 1]}'
      : '${d.day} ${RuDate.monthsGenitive[d.month - 1]}';
}
