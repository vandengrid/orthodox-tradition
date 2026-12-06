/// Paschalia — date of Pascha (Easter) and movable feasts.
///
/// Ported from `MyCalendar.getEaster()` in the original Android app, which uses
/// Gauss's algorithm. The Julian Paschal full moon is computed, then offset for
/// the Gregorian ("new style") calendar (+13 days in the 20th–21st centuries).
class Pascha {
  /// Returns the date of Pascha for [year] on the new (Gregorian) style.
  ///
  /// Uses Gauss's algorithm to obtain the Julian Paschal date, then applies the
  /// +13 day Julian→Gregorian offset (valid for 1900–2099). Dates are built via
  /// the [DateTime] constructor (which normalises day overflow), keeping them at
  /// local midnight and free of daylight-saving drift.
  static DateTime easter(int year) {
    final a = (19 * (year % 19) + 15) % 30;
    final b = (2 * (year % 4) + 4 * (year % 7) + 6 * a + 6) % 7;
    final marchDay = 22 + a + b; // Julian, 1-based count from 1 March
    return DateTime(year, 3, marchDay + 13);
  }

  /// Day offset from a base date, DST-safe (calendar normalisation).
  static DateTime _offset(DateTime base, int days) =>
      DateTime(base.year, base.month, base.day + days);

  /// The movable feasts of the highest rank: Pascha itself, plus the three of
  /// the Twelve Great Feasts whose dates are derived from it.
  ///
  /// `data_calendar.ru_great_holiday` is keyed on `(month, day)` with no year
  /// column, so it can only hold the *immovable* great feasts. Anything that
  /// ranks days from that column alone silently omits these — including Pascha,
  /// the most important day in the calendar.
  static Map<String, DateTime> movableGreatFeasts(int year) {
    final pascha = easter(year);
    return {
      'Вход Господень в Иерусалим': _offset(pascha, -7),
      'Пасха. Светлое Христово Воскресение': pascha,
      'Вознесение Господне': _offset(pascha, 39),
      'День Святой Троицы. Пятидесятница': _offset(pascha, 49),
    };
  }

  /// Movable feasts keyed by their offset in days from Pascha.
  static Map<String, DateTime> movableFeasts(int year) {
    final pascha = easter(year);
    DateTime off(int days) => _offset(pascha, days);
    return {
      'Неделя о мытаре и фарисее': off(-70),
      'Неделя о блудном сыне': off(-63),
      'Вселенская родительская (мясопустная) суббота': off(-57),
      'Неделя мясопустная (о Страшном Суде)': off(-56),
      'Неделя сыропустная (Прощёное воскресенье)': off(-49),
      'Начало Великого поста': off(-48),
      'Вход Господень в Иерусалим (Вербное воскресенье)': off(-7),
      'Великий Четверг': off(-3),
      'Великая Пятница': off(-2),
      'Великая Суббота': off(-1),
      'Пасха. Светлое Христово Воскресение': pascha,
      'Радоница': off(9),
      'Преполовение Пятидесятницы': off(24),
      'Вознесение Господне': off(39),
      'Троицкая родительская суббота': off(48),
      'День Святой Троицы. Пятидесятница': off(49),
      'День Святого Духа': off(50),
      'Неделя всех святых': off(56),
    };
  }
}
