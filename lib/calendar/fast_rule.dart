/// Which fasting practice the calendar shows: the day header, its tint and the
/// month grid all follow the reader's choice.
///
/// - [typikon] — the Typikon itself (ch. 32–33), without the relaxations the
///   official grid adds (for example fish on a weekday with a vigil saint).
///   The default for every interface language.
/// - [mp] — the Moscow Patriarchate's official grid (rop.ru), the stored
///   per-year `p{year}` column.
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

  /// The Russian fast string to show under [rule], from the stored grid string
  /// [stored] and the day's info text [info] (both from the stored window).
  static String resolve(String rule, String stored, String info) {
    if (rule == typikon) return typikonLine(info) ?? stored;
    return stored;
  }
}
