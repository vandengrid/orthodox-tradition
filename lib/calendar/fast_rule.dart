import 'fast_degree.dart';

/// Which fasting practice the calendar shows: the day header, its tint and the
/// month grid all follow the reader's choice.
///
/// - [typikon] — the Typikon itself (ch. 32–33), without the relaxations the
///   official grid adds (for example fish on a weekday with a vigil saint).
///   The default for every interface language.
/// - [mp] — the Moscow Patriarchate's official grid (rop.ru), the stored
///   per-year `p{year}` column, shown exactly as stored.
///
/// Where the Typikon comes from, per year of the stored window:
/// - **2025 onward** the `p{year}` column holds the official grid, and the
///   day's `p{year}_info` carries the Typikon reading as a separate line after
///   «Ниже дополнительно приводится пост по Типикону…». That line is present on
///   the days where the two can differ; a day without it reads the same in both.
/// - **2022–2024** the `p{year}` column itself was compiled by the Typikon (its
///   info text quotes the Typikon chapter for each day), so it is used as is.
/// - Outside the stored window every rule falls back to the computed strict
///   Typikon floor ([MovableCalendar.fastLabel]), as before.
///
/// Both stored readings follow the Moscow Patriarchate's «Богослужебные
/// указания», which add dates in square brackets to the Typikon's list of great
/// saints in the Nativity Fast (Russian saints, and days when a polyeleos or
/// doxology service *may* be served). The Typikon rule takes those relaxations
/// back out: see [_bracketedNativityDates].
class FastRule {
  const FastRule._();

  static const mp = 'mp';
  static const typikon = 'typikon';

  /// Every rule the app offers, in the order the settings list shows them.
  static const options = [typikon, mp];

  static final _typikonLine = RegExp(
      r'Ниже дополнительно приводится пост по Типикону[^<]*<b>([^<]*)</b>');

  /// The Typikon reading the day's info text carries, normalised ("Рождественский
  /// пост (масло)."), or null when the text has none.
  static String? typikonLine(String info) {
    final m = _typikonLine.firstMatch(info);
    if (m == null) return null;
    final line = m.group(1)!.replaceAll(RegExp(r'\s+'), ' ').trim();
    return line.isEmpty ? null : line;
  }

  /// The old-style dates (month, day) the «Богослужебные указания» add in
  /// square brackets to the Typikon's list of great saints in the Nativity
  /// Fast, as the day's own note quotes it:
  ///
  /// «…ноября: 16, [17, 19, 23,] 25, [27, 28,] 30; декабря: [1, 3,] 4, 5, 6,
  /// [7,] 9, [10, 13, 15,] 17, [18,] 20…»
  ///
  /// The Typikon's own list is the dates outside the brackets. On a bracketed
  /// date the stored readings relax a weekday (oil and wine on Mon/Wed/Fri, fish
  /// on Tue/Thu) as for a great saint; the Typikon itself keeps the ordinary
  /// weekday rule. Saturdays and Sundays are unaffected (fish either way).
  static const _bracketedNativityDates = {
    (11, 17), (11, 19), (11, 23), (11, 27), (11, 28),
    (12, 1), (12, 3), (12, 7), (12, 10), (12, 13), (12, 15), (12, 18),
  };

  static const _nativitySeason = 'Рождественский пост';

  /// The old-style (Julian) date for a new-style [date]: 13 days earlier,
  /// valid 1900–2099 like the rest of the calendar.
  static (int, int) _oldStyle(DateTime date) {
    final os = DateTime.utc(date.year, date.month, date.day)
        .subtract(const Duration(days: 13));
    return (os.month, os.day);
  }

  /// The Russian fast string to show under [rule], from the stored grid string
  /// [stored] and the day's info text [info] (both from the stored window), for
  /// the new-style [date].
  static String resolve(String rule, String stored, String info, DateTime date) {
    if (rule != typikon) return stored;
    final line = typikonLine(info) ?? stored;
    return _withoutBracketedRelaxation(line, date);
  }

  /// [line] with a bracketed-date relaxation taken back out: on a Nativity Fast
  /// weekday whose old-style date is only in the brackets, the ordinary weekday
  /// rule — сухоядение on Mon/Wed/Fri, oil and wine on Tue/Thu. Never makes a
  /// day laxer than [line].
  static String _withoutBracketedRelaxation(String line, DateTime date) {
    if (!line.startsWith(_nativitySeason)) return line;
    if (!_bracketedNativityDates.contains(_oldStyle(date))) return line;
    final weekday = date.weekday;
    if (weekday == DateTime.saturday || weekday == DateTime.sunday) return line;
    final monWedFri = weekday == DateTime.monday ||
        weekday == DateTime.wednesday ||
        weekday == DateTime.friday;
    final base = monWedFri ? 'сухоядение' : 'масло';
    final baseLine = '$_nativitySeason ($base).';
    final stricter =
        parseFast(baseLine).degree.index > parseFast(line).degree.index;
    return stricter ? baseLine : line;
  }
}
