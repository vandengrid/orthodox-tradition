/// Russian calendar formatting helpers (ported from MyCalendar).
class RuDate {
  static const monthsGenitive = [
    'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
    'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря',
  ];

  static const monthsNominative = [
    'Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь',
    'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь',
  ];

  // DateTime.weekday: Mon=1 .. Sun=7
  static const _weekdayLongCaps = [
    'ПОНЕДЕЛЬНИК', 'ВТОРНИК', 'СРЕДА', 'ЧЕТВЕРГ',
    'ПЯТНИЦА', 'СУББОТА', 'ВОСКРЕСЕНЬЕ',
  ];

  static const _weekdayLong = [
    'Понедельник', 'Вторник', 'Среда', 'Четверг',
    'Пятница', 'Суббота', 'Воскресенье',
  ];

  static const weekdayShort = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

  static String weekdayCaps(DateTime d) => _weekdayLongCaps[d.weekday - 1];
  static String weekday(DateTime d) => _weekdayLong[d.weekday - 1];

  static String monthName(int month) => monthsNominative[month - 1];

  /// "28 мая 2026" style.
  static String full(DateTime d) =>
      '${d.day} ${monthsGenitive[d.month - 1]} ${d.year}';

  /// Old-style (Julian) date: new style minus 13 days.
  static String oldStyle(DateTime d) {
    final o = d.subtract(const Duration(days: 13));
    return '${o.day} ${monthsGenitive[o.month - 1]} (ст. ст.)';
  }
}
