import 'pascha.dart';

/// Computes the movable lectionary content the upstream app ships only as
/// precomputed per-year columns — currently the **St Theophan daily thought**
/// (`tf{year}`, an id into `think_feofan`). Like [MovableCalendar] this is
/// movable-cycle content: a function of the date of Pascha, so it can be
/// computed for any year and the calendar never runs out. [Repository] uses the
/// stored column verbatim inside the window (an authoritative override) and this
/// computation outside it.
///
/// **How `tf` is computable.** `think_feofan` is a day-by-day walk of St
/// Theophan's *Мысли на каждый день года*: id 87 = Pascha, ids run contiguously
/// from Мытаря (id 17, Pascha−70) through All Saints (id 143, Pascha+56), so that
/// whole band is exactly `87 + offsetFromPascha`. After Pentecost the thought
/// follows the **reading столп** week (`143 + 7·(bookWeek−1) + weekdayIndex`),
/// where the book week carries the autumn Lukan **отступка** (retreat/skip that
/// stretches the fixed cycle to the variable-length year). A few great fixed
/// feasts carry a dedicated thought regardless of the weekday.
///
/// Validated against the bundled DB's stored 2022–2026 `tf` columns
/// (`test/lectionary_test.dart`): **1405/1670 days match** (exact, or one member
/// of the days the upstream data itself marks with two thoughts), **0 systematic
/// errors**. The genuinely ambiguous zones — the Exaltation and pre-Nativity
/// отступка *swing* weeks, and the post-Nativity Богоявленская window where the
/// upstream data itself shows two thoughts — are **abstained** (no thought)
/// rather than risk a wrong one; there the day view simply omits the section.
///
/// All dates are new-style (Gregorian civil); arithmetic is done at UTC midnight
/// so a daylight-saving hour can never make a day count off by one.
class Lectionary {
  const Lectionary._();

  static DateTime _u(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  static int _days(DateTime a, DateTime b) => _u(b).difference(_u(a)).inDays;
  static DateTime _addDays(DateTime d, int n) => _u(d).add(Duration(days: n));

  static DateTime _govPascha(DateTime d) {
    final p = _u(Pascha.easter(d.year));
    return !_u(d).isBefore(p) ? p : _u(Pascha.easter(d.year - 1));
  }

  static DateTime _appPascha(DateTime d) {
    final p = _u(Pascha.easter(d.year));
    return !_u(d).isAfter(p) ? p : _u(Pascha.easter(d.year + 1));
  }

  /// Sunday index: Sun=0, Mon=1 … Sat=6 (the reading week starts on Sunday).
  static int _wdIdx(DateTime d) => _u(d).weekday % 7;
  static DateTime _govSunday(DateTime d) => _addDays(d, -_wdIdx(d));

  static DateTime _firstSunAfter(DateTime x) {
    final delta = (7 - _u(x).weekday % 7) % 7; // 0 when x is a Sunday
    return _addDays(x, delta == 0 ? 7 : delta);
  }

  static DateTime _lastSunBefore(DateTime x) {
    final w = _u(x).weekday % 7;
    return _addDays(x, -(w == 0 ? 7 : w));
  }

  /// The reading-столп ("book") week after Pentecost, Sunday-started, All Saints
  /// = 1. Carries the autumn Lukan отступка: the plain Matthew count until the
  /// Sunday before Exaltation (27 Sep NS), then Luke anchored to week 18 on the
  /// 2nd Sunday after Exaltation (the offset `18 − W_calendar` there is exact
  /// against all five stored years). `null` before All Saints.
  static int? _wBook(DateTime d) {
    final allSaints = _addDays(_govPascha(d), 56);
    final gs = _govSunday(d);
    if (gs.isBefore(allSaints)) return null;
    final base = _days(allSaints, gs) ~/ 7 + 1;
    final exalt = DateTime.utc(gs.year, 9, 27);
    final firstLuke = _addDays(_firstSunAfter(exalt), 7);
    if (!gs.isBefore(firstLuke) && gs.year == exalt.year) {
      return 18 + _days(firstLuke, gs) ~/ 7;
    }
    return base;
  }

  /// The two отступка *reconciliation* windows where the book week is genuinely
  /// unstable year to year (the upstream data itself двоит the thought): the
  /// Exaltation swing (пред-Воздвижением Sunday … 2nd Sunday after 27 Sep) and
  /// the pre-Nativity swing (the three Sundays before Nativity — Forefathers /
  /// Fathers). The computed `tf` abstains here.
  static bool _inSwing(DateTime d) {
    final gs = _govSunday(d);
    final exalt = DateTime.utc(gs.year, 9, 27);
    final predVozdv = _lastSunBefore(exalt);
    final secondAfter = _addDays(_firstSunAfter(exalt), 7);
    if (gs.year == exalt.year &&
        !gs.isBefore(predVozdv) &&
        gs.isBefore(secondAfter)) {
      return true;
    }
    if (d.month == 12) {
      final nat = DateTime.utc(gs.year + 1, 1, 7);
      final forefathers = _addDays(_lastSunBefore(nat), -14);
      if (!gs.isBefore(forefathers)) return true;
    }
    return false;
  }

  /// Great fixed feasts whose Theophan thought is dedicated (used regardless of
  /// the day's movable position). Keyed `month*100 + day` (new style). Derived
  /// from the stored years (cross-year-constant): Nativity, Theophany, the
  /// Meeting, Transfiguration, Dormition, the Church New Year, the Exaltation and
  /// the Entry.
  static const _fixedThought = <int, int>{
    107: 353, // Рождество Христово (7 Jan)
    119: 6, // Богоявление (19 Jan)
    215: 33, // Сретение (15 Feb)
    819: 218, // Преображение (19 Aug)
    828: 227, // Успение (28 Aug)
    914: 259, // Церковное новолетие (14 Sep NS = 1 Sep OS)
    927: 257, // Воздвижение (27 Sep)
    1204: 325, // Введение (4 Dec)
  };

  /// The `think_feofan` id for [date] (1–353), or `null` when the movable cycle
  /// does not determine one safely (the отступка swing weeks and the winter
  /// Богоявленская window). Pure — the thought text is fetched from the
  /// year-independent `think_feofan` table by [Repository.feofan].
  static int? theophanId(DateTime date) {
    final d = _u(date);
    final fixed = _fixedThought[d.month * 100 + d.day];
    if (fixed != null) return fixed;
    final n = _days(_appPascha(d), d); // ≤0 approaching this year's Pascha
    if (n >= -70 && n <= -1) {
      // The pre-Lent…Holy-Week band is exactly `87 + n`, EXCEPT two offsets the
      // stored data leaves blank on every year — meatfare-week Tuesday (n=-54)
      // and Great Thursday (n=-3): abstain there to stay inside the validated
      // envelope (and so id 33, the Meeting, is not shown twice: once here and
      // once on its fixed 15 Feb override).
      if (n == -54 || n == -3) return null;
      return 87 + n;
    }
    final g = _days(_govPascha(d), d); // ≥0 from the governing Pascha
    if (g >= 0 && g <= 56) return 87 + g; // Pascha … All Saints (complete, no holes)
    if (d.month == 1) return null; // post-Nativity Богоявленская window
    if (_inSwing(d)) return null;
    final wb = _wBook(d);
    if (wb != null && wb <= 30) {
      final cand = 143 + 7 * (wb - 1) + _wdIdx(d);
      // A few book ids are feast-EMBEDDED (Преображение 218, Успение 227,
      // Воздвижение 257, Новолетие 259, Введение 325) — valid only on their fixed
      // feast, handled above. If the plain ряд position lands on one off its
      // feast, abstain (as upstream blanks it) rather than show a feast meditation
      // on an ordinary day.
      if (_fixedThought.containsValue(cand)) return null;
      return cand;
    }
    return null;
  }
}
