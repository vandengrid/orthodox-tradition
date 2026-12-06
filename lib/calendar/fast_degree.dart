/// Degrees of fasting, parsed from the `p{year}` column.
///
/// That column reads `<период> (<степень>)`, e.g. "Великий пост (пища без
/// масла)", or plain "Поста нет.". Across 2026 there are 21 distinct values and
/// every one resolves here — see `test/fast_degree_test.dart`, which asserts that
/// against the shipped data rather than against a fixture.
library;

/// What is permitted on the day, ordered from no fast to total abstinence.
///
/// The order is the traditional relaxation hierarchy: fish permitted is a milder
/// day than oil-only, which is milder than cooked food without oil, and so on.
/// [index] is therefore meaningful and is what the month grid renders.
enum FastDegree {
  /// Поста нет.
  none,

  /// Сплошная седмица / мясопуст: no meat, everything else permitted.
  noMeat,

  /// Рыба (and рыбная икра) permitted.
  fish,

  /// Масло / вино permitted — the common "постный день (масло)".
  oil,

  /// Cooked food, no oil.
  noOil,

  /// Сухоядение.
  dry,

  /// Полное воздержание от пищи.
  total;

  // The human-readable label is localized — see fastDegreeLabel in
  // lib/l10n/labels.dart. The degree itself carries only ordering (index) and
  // whether it is a fast.

  /// Whether the day is a fast at all.
  ///
  /// [noMeat] is *not*: the column spells those days «Поста нет (воздержание от
  /// мяса)» — сплошная седмица, a relaxation rather than a fast — so the grid
  /// draws no bar for them. The value is still distinguished because the day view
  /// says so in words.
  bool get isFast => index >= FastDegree.fish.index;
}

/// The fast for one day: its degree, and the period it belongs to.
class DayFast {
  final FastDegree degree;

  /// "Великий пост", "Петров пост", "Постный день"… empty when there is no fast.
  final String period;

  const DayFast({required this.degree, required this.period});

  static const empty = DayFast(degree: FastDegree.none, period: '');
}

/// Parses a `p{year}` value.
///
/// Matching is on the parenthetical, longest and most specific first, because
/// several degrees share words: "пища без масла" contains "масла", which is also
/// how the oil days are spelled.
DayFast parseFast(String? raw) {
  final text = (raw ?? '').trim();
  if (text.isEmpty || text == '#' || text == '0') return DayFast.empty;

  final lower = text.toLowerCase();

  // Period: everything before the parenthesis, minus the trailing full stop.
  final parenIndex = text.indexOf('(');
  final period = (parenIndex >= 0 ? text.substring(0, parenIndex) : text)
      .replaceAll('.', '')
      .trim();

  // "Поста нет (воздержание от мяса)" is still a relaxation worth showing, but
  // it is not a fast; check it before the general "поста нет".
  if (lower.contains('поста нет')) {
    return DayFast(
      degree: lower.contains('мяса') ? FastDegree.noMeat : FastDegree.none,
      period: lower.contains('мяса') ? 'Без мяса' : '',
    );
  }

  FastDegree degree;
  if (lower.contains('полное воздержание')) {
    degree = FastDegree.total;
  } else if (lower.contains('сухоядение')) {
    degree = FastDegree.dry;
  } else if (lower.contains('без масла')) {
    // Must precede the oil check: this phrase contains "масла".
    degree = FastDegree.noOil;
  } else if (lower.contains('икра') || lower.contains('рыба')) {
    degree = FastDegree.fish;
  } else if (lower.contains('масло') ||
      lower.contains('маслом') ||
      lower.contains('вино')) {
    // "хлеб, овощи и вино" lands here: wine is the relaxation that defines it.
    degree = FastDegree.oil;
  } else {
    // A named fast with an unrecognised (or absent) degree is a fast, and the
    // safe floor is the strict one — xerophagy — not oil. Guessing oil here is
    // what made every computed out-of-window Lenten day read "масло, вино";
    // strict-by-default never shows a day as laxer than it really is. Recognised
    // strict phrasings without the enum word (e.g. "хлеб и вода") land here too.
    degree = FastDegree.dry;
  }
  return DayFast(degree: degree, period: period);
}
