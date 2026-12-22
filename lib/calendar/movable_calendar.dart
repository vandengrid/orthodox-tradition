import 'pascha.dart';

/// Computes the movable per-day calendar content that the upstream app ships
/// only as precomputed per-year columns (`r{year}` — week label + tone, and the
/// season part of `p{year}` — the fast) for a fixed 4–5 year window.
///
/// These are not one-off data: they are movable-cycle content, functions of the
/// date of Pascha (see [Pascha]). The upstream author precomputes them because
/// the *readings* (`gr{year}`) are genuinely hard (a lectionary engine with the
/// отступка/преступка transpositions — see [ReadingsEngine]); the week/tone and
/// the fast *season* are cleanly computable. This class computes those two, so the calendar never runs
/// out: [Repository] uses the stored column when it has one (an authoritative
/// override) and falls back to this computation for any other year.
///
/// Validated against the bundled DB's stored 2022–2026 columns
/// (`test/movable_calendar_test.dart`): the **tone is exact** (1818/1818 rows),
/// the **week number + period is exact** (bar one upstream typo and the
/// Лазарева-суббота label granularity), and the **fast season is ±exact**
/// (1825/1826; the one miss is an upstream inconsistency). The *meal degree*
/// (fish/oil/xerophagy) is computed as the **strict Typikon floor** — xerophagy
/// on fast weekdays, oil+wine on the Saturdays/Sundays of a multi-day fast, and
/// the fixed points of the Great-Lent arc (see [_fastDegreeWord]). The finer
/// relaxations flex to the *rank of the fixed feast landing that day* (a
/// polyeleos saint lifting a weekday to oil/fish, the Apostles'/Nativity fish
/// days) and cannot be derived from the movable cycle alone, so the stored
/// per-year grid remains authoritative in-window (it overrides) and an
/// out-of-window computed day is never laxer than the Typikon (see
/// [computedNote]).
///
/// All dates are new-style (Gregorian civil); the Julian Pascha is offset +13,
/// matching [Pascha] (valid 1900–2099). Everything is anchored on the
/// **governing Pascha** — the most recent Pascha on or before the date — because
/// the tone and week-number cycles run continuously from one Pascha to the next.
class MovableCalendar {
  const MovableCalendar._();

  /// Disclosure shown as the fast's "info" line for a computed (out-of-window)
  /// year, so the reader knows it is derived, not the official published grid.
  static const computedNote =
      'Пост рассчитан по подвижному кругу от даты Пасхи. Степень трапезы дана по '
      'Уставу (строгий минимум: седмичные дни — сухоядение, суббота и воскресенье '
      'многодневного поста — с маслом и вином). Послабления по случаю праздника '
      '(рыба, масло в седмичный день) в официальной сетке Издательства Московской '
      'Патриархии назначаются по рангу совпавшего неподвижного праздника и здесь '
      'не учитываются.';

  static DateTime _governingPascha(DateTime d) {
    final p = Pascha.easter(d.year);
    return !d.isBefore(p) ? p : Pascha.easter(d.year - 1);
  }

  /// The Pascha the date is *approaching* (this year's if on/before it, else next
  /// year's) — the anchor for the pre-Lenten and Lenten cycle.
  static DateTime _approachingPascha(DateTime d) {
    final p = Pascha.easter(d.year);
    return !d.isAfter(p) ? p : Pascha.easter(d.year + 1);
  }

  // Use UTC midnights so the difference is a pure calendar-day count, free of any
  // daylight-saving hour that would make .inDays off by one near a DST boundary.
  static int _daysBetween(DateTime a, DateTime b) =>
      DateTime.utc(b.year, b.month, b.day)
          .difference(DateTime.utc(a.year, a.month, a.day))
          .inDays;

  // Bright Week daily tones (Mon..Sat of the week after Pascha); tone 7 is skipped.
  static const _brightTone = {1: 2, 2: 3, 3: 4, 4: 5, 5: 6, 6: 8};

  /// The tone (глас) 1–8, or `null` on Pascha itself. Exact vs the stored data.
  static int? tone(DateTime date) {
    final g = _daysBetween(_governingPascha(date), date);
    if (g == 0) return null;
    if (g >= 1 && g <= 6) return _brightTone[g];
    final w = g ~/ 7; // full weeks since Pascha
    return ((w - 1) % 8) + 1;
  }

  // --- week / period ---------------------------------------------------------

  /// Weekday of [date] with Monday=0 … Sunday=6.
  static int _wd(DateTime d) => d.weekday % 7 == 0 ? 6 : d.weekday - 1;
  // (DateTime.weekday: Mon=1..Sun=7 → Mon=0..Sun=6)

  /// The full week label with tone, e.g.
  /// "Неделя 15-я по Пятидесятнице. Глас 6-й" or "Седмица 3-я Великого поста.
  /// Глас 7-й". Canonical wording (the stored upstream strings vary year to year
  /// and carry typos; this generates one consistent, correct form).
  ///
  /// The core (kind + number + period + tone) and the principal named days
  /// (Antipascha, All Saints, Russian Saints, the Bright-week and Holy-week days,
  /// the pre-Lenten Sundays) are emitted; the smaller fixed×movable
  /// commemorations that the stored strings sometimes append (Крестопоклонная,
  /// Торжество Православия, Святки, «по Богоявлении/по Воздвижении», the
  /// remembrance Saturdays, etc.) are **not** reproduced for computed years — the
  /// day's saints/feasts still come from the year-independent `ru_*_holiday`
  /// columns shown separately, so nothing is actually lost from the day view.
  ///
  /// [lang] selects Russian (the default, and byte-identical to the stored
  /// upstream cells) or English. The English wording follows ROCOR / Jordanville
  /// (Slavic-tradition) usage, matching the feast names in
  /// [lib/l10n/content_l10n.dart] ("Sunday of the Publican and the Pharisee",
  /// "Pentecost. The Day of the Holy Trinity", "Great and Holy Friday",
  /// "Tone N"). Both languages render the same structured classification, so they
  /// cannot drift apart.
  static String weekLabel(DateTime date, {String lang = 'ru'}) {
    final c = _classify(date);
    final core = lang == 'en' ? _renderEn(c) : _renderRu(c);
    final t = tone(date);
    if (t == null) return core; // Pascha
    return lang == 'en' ? '$core Tone $t' : '$core Глас $t-й';
  }

  /// Language-independent classification of the movable week: the period
  /// [seg], the week/Sunday [num] where applicable, whether it is a Sunday
  /// [sun] (Неделя) or a weekday week (Седмица), and a [special] key for the
  /// named days/feasts. The RU and EN renderers both read this, so the branching
  /// logic (the correctness-critical part) exists once.
  static ({String seg, int? num, bool sun, String? special}) _classify(
      DateTime date) {
    final g = _daysBetween(_governingPascha(date), date);
    final n = _daysBetween(_approachingPascha(date), date); // <=0 before that Pascha
    final sun = _wd(date) == 6;
    final comingSunG = g + (6 - _wd(date)); // Sunday that ends this Mon–Sun week

    if (g == 0) return (seg: 'pascha', num: null, sun: sun, special: 'pascha');
    if (g >= 1 && g <= 6) {
      return (seg: 'bright', num: g, sun: sun, special: 'bright');
    }
    if (n >= -70 && n < 0) return _classifyPrelentLent(n, sun);
    // Paschal season: Antipascha (g=7) … Pentecost/Троица (g=49). Седмица follows
    // its Неделя here, so both kinds take num = g//7 + 1.
    if (g >= 7 && g <= 49) {
      final special = sun
          ? switch (g) {
              7 => 'antipascha',
              14 => 'myrrh',
              21 => 'paralytic',
              28 => 'samaritan',
              35 => 'blind',
              49 => 'pentecost',
              _ => null,
            }
          : null;
      return (seg: 'afterPascha', num: g ~/ 7 + 1, sun: sun, special: special);
    }
    // After Pentecost: седмица N precedes неделя N → number by the coming Sunday.
    final num = (comingSunG - 56) ~/ 7 + 1;
    final special = g == 56 ? 'allSaints' : (g == 63 ? 'russianSaints' : null);
    return (seg: 'afterPentecost', num: num, sun: sun, special: special);
  }

  static ({String seg, int? num, bool sun, String? special}) _classifyPrelentLent(
      int n, bool sun) {
    final special = switch (n) {
      -70 => 'publican',
      -63 => 'prodigal',
      -57 => 'meatfareSat',
      -56 => 'meatfare',
      -49 => 'cheesefareSun',
      -8 => 'lazarus',
      -7 => 'palm',
      _ => null,
    };
    if (special != null) {
      return (seg: 'named', num: null, sun: sun, special: special);
    }
    if (n >= -69 && n <= -64) return (seg: 'prelentPrep', num: 1, sun: sun, special: null);
    if (n >= -62 && n <= -58) return (seg: 'prelentPrep', num: 2, sun: sun, special: null);
    if (n >= -55 && n <= -50) return (seg: 'cheesefare', num: null, sun: sun, special: null);
    if (n >= -6 && n <= -1) return (seg: 'holyWeek', num: n, sun: sun, special: null);
    // Weeks of Great Lent: Clean Monday n=-48 → week 1.
    return (seg: 'greatLent', num: (n + 48) ~/ 7 + 1, sun: sun, special: null);
  }

  static String _renderRu(({String seg, int? num, bool sun, String? special}) c) {
    final kind = c.sun ? 'Неделя' : 'Седмица';
    switch (c.special) {
      case 'pascha':
        return 'Пасха. Светлое Христово Воскресение.';
      case 'bright':
        const d = {1: 'Понедельник', 2: 'Вторник', 3: 'Среда', 4: 'Четверг', 5: 'Пятница', 6: 'Суббота'};
        return 'Светлая седмица – сплошная. ${d[c.num]} Светлой седмицы.';
      case 'publican':
        return 'Неделя о мытаре и фарисее.';
      case 'prodigal':
        return 'Неделя о блудном сыне.';
      case 'meatfareSat':
        return 'Вселенская родительская (мясопустная) суббота.';
      case 'meatfare':
        return 'Неделя мясопустная, о Страшном суде.';
      case 'cheesefareSun':
        return 'Неделя сыропустная. Прощёное воскресенье.';
      case 'lazarus':
        return 'Седмица 6-я Великого поста (седмица ваий). Лазарева суббота.';
      case 'palm':
        return 'Неделя ваий (Вербное воскресенье). Вход Господень в Иерусалим.';
    }
    switch (c.seg) {
      case 'prelentPrep':
        final s = c.num == 1 ? ' (сплошная)' : '';
        return '$kind ${c.num}-я приуготовительная к Великому посту$s.';
      case 'cheesefare':
        return '$kind сырная (масленица) – сплошная.';
      case 'holyWeek':
        const d = {-6: 'Великий Понедельник', -5: 'Великий Вторник', -4: 'Великая Среда', -3: 'Великий Четверг', -2: 'Великая Пятница', -1: 'Великая Суббота'};
        return 'Страстная седмица. ${d[c.num]}.';
      case 'greatLent':
        return '$kind ${c.num}-я Великого поста.';
      case 'afterPascha':
        final name = switch (c.special) {
          'antipascha' => ' Антипасха, апостола Фомы.',
          'myrrh' => ' Святых жён-мироносиц.',
          'paralytic' => ' О расслабленном.',
          'samaritan' => ' О самаряныне.',
          'blind' => ' О слепом.',
          'pentecost' => ' День Святой Троицы. Пятидесятница.',
          _ => '',
        };
        return '$kind ${c.num}-я по Пасхе.$name';
      case 'afterPentecost':
        final name = switch (c.special) {
          'allSaints' => ' Всех святых.',
          'russianSaints' => ' Всех святых, в земле Русской просиявших.',
          _ => '',
        };
        return '$kind ${c.num}-я по Пятидесятнице.$name';
    }
    return '';
  }

  static String _renderEn(({String seg, int? num, bool sun, String? special}) c) {
    final kind = c.sun ? 'Sunday' : 'Week';
    switch (c.special) {
      case 'pascha':
        return 'Pascha. The Bright Resurrection of Christ.';
      case 'bright':
        const d = {1: 'Monday', 2: 'Tuesday', 3: 'Wednesday', 4: 'Thursday', 5: 'Friday', 6: 'Saturday'};
        return 'Bright Week. Bright ${d[c.num]}.';
      case 'publican':
        return 'Sunday of the Publican and the Pharisee.';
      case 'prodigal':
        return 'Sunday of the Prodigal Son.';
      case 'meatfareSat':
        return 'Meatfare Saturday of the Dead (Universal Commemoration).';
      case 'meatfare':
        return 'Meatfare Sunday (of the Last Judgment).';
      case 'cheesefareSun':
        return 'Cheesefare Sunday (Forgiveness Sunday).';
      case 'lazarus':
        return 'Lazarus Saturday.';
      case 'palm':
        return 'The Entry of the Lord into Jerusalem (Palm Sunday).';
    }
    switch (c.seg) {
      case 'prelentPrep':
        final s = c.num == 1 ? ' (fast-free)' : '';
        return '${_ord(c.num!)} Pre-Lenten Week$s.';
      case 'cheesefare':
        return 'Cheesefare Week (Maslenitsa).';
      case 'holyWeek':
        const d = {-6: 'Monday', -5: 'Tuesday', -4: 'Wednesday', -3: 'Thursday', -2: 'Friday', -1: 'Saturday'};
        return 'Great and Holy ${d[c.num]}.';
      case 'greatLent':
        return '${_ord(c.num!)} $kind of Great Lent.';
      case 'afterPascha':
        final name = switch (c.special) {
          'antipascha' => ' Antipascha (Thomas Sunday).',
          'myrrh' => ' Sunday of the Myrrh-bearing Women.',
          'paralytic' => ' Sunday of the Paralytic.',
          'samaritan' => ' Sunday of the Samaritan Woman.',
          'blind' => ' Sunday of the Blind Man.',
          'pentecost' => ' Pentecost. The Day of the Holy Trinity.',
          _ => '',
        };
        return '${_ord(c.num!)} $kind after Pascha.$name';
      case 'afterPentecost':
        final name = switch (c.special) {
          'allSaints' => ' Sunday of All Saints.',
          'russianSaints' => ' Sunday of All Saints of Russia.',
          _ => '',
        };
        return '${_ord(c.num!)} $kind after Pentecost.$name';
    }
    return '';
  }

  /// English ordinal: 1→"1st", 2→"2nd", 3→"3rd", 4→"4th", 11→"11th", 21→"21st".
  static String _ord(int n) {
    final mod100 = n % 100;
    if (mod100 >= 11 && mod100 <= 13) return '${n}th';
    return switch (n % 10) { 1 => '${n}st', 2 => '${n}nd', 3 => '${n}rd', _ => '${n}th' };
  }

  // --- fast ------------------------------------------------------------------

  /// The fast label for the day, e.g. "Поста нет.", "Великий пост (сухоядение).",
  /// "Петров пост (масло).". Season + the computed meal degree (see
  /// [_fastDegreeWord]). [lang] 'en' translates both via [translateFast].
  static String fastLabel(DateTime date, {String lang = 'ru'}) {
    final season = _fastSeason(date);
    final degree = _fastDegreeWord(date, season);
    final ru = degree.isEmpty ? '$season.' : '$season ($degree).';
    return lang == 'en' ? translateFast(ru) : ru;
  }

  /// The computed meal degree for [date] as the Russian Typikon word that fills
  /// the fast-label parenthetical ('' when the season carries none — a fast-free
  /// day or the cheesefare no-meat relaxation, both spelled "Поста нет…").
  ///
  /// Follows the monastic Typikon (ch. 32–33), which the Moscow Patriarchate and
  /// ROCOR share. Only the deterministic, Pascha-anchored skeleton is emitted:
  /// **сухоядение (xerophagy) is the strict floor**, relaxed to oil+wine on the
  /// Saturdays and Sundays of a multi-day fast, plus the fixed points of the
  /// Great-Lent arc (Clean Monday total, Lazarus Saturday caviar, Palm Sunday
  /// fish, Great Thursday oil, Great Friday total, Great Saturday wine).
  ///
  /// The finer relaxations — a polyeleos/vigil saint lifting a weekday to oil or
  /// fish, the Paschal-season Wed/Fri fish, the Apostles'/Nativity fish days,
  /// Annunciation/Transfiguration — flex to the *rank of the fixed feast landing
  /// that day* and cannot be derived from the movable cycle alone, so they stay
  /// the stored per-year grid's job (it overrides in-window). Out of window we
  /// therefore show the strict floor and are **never laxer** than the Typikon.
  static String _fastDegreeWord(DateTime date, String season) {
    // Fast-free seasons (incl. "Поста нет (воздержание от мяса)") carry no degree.
    if (season.startsWith('Поста нет')) return '';

    // Great Lent & Holy Week: the fixed points of the arc first.
    if (season == 'Великий пост') {
      final n = _daysBetween(_approachingPascha(date), date);
      switch (n) {
        case -48:
          return 'полное воздержание от пищи'; // Clean Monday
        case -8:
          return 'рыбная икра'; // Lazarus Saturday (caviar, not fish)
        case -7:
          return 'рыба'; // Palm Sunday
        case -3:
          return 'масло'; // Great Thursday
        case -2:
          return 'полное воздержание от пищи'; // Great Friday
        case -1:
          return 'масло'; // Great Saturday (wine)
      }
    }

    // A multi-day fast relaxes to oil+wine on Saturdays and Sundays; every other
    // fast day (Lenten weekdays, ordinary/Paschal Wed–Fri, the fixed fast-feasts)
    // holds the strict xerophagy floor.
    final weekend =
        date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
    return weekend && _isMultiDayFast(season) ? 'масло' : 'сухоядение';
  }

  static bool _isMultiDayFast(String season) =>
      season == 'Великий пост' ||
      season == 'Петров пост' ||
      season == 'Успенский пост' ||
      season == 'Рождественский пост';

  static const _fastSeasonEn = {
    'Поста нет': 'No fast',
    'Постный день': 'Fast day',
    'Великий пост': 'Great Lent',
    'Рождественский пост': 'Nativity Fast',
    'Петров пост': "Apostles' Fast",
    'Успенский пост': 'Dormition Fast',
  };

  static const _fastDegreeEn = {
    'масло': 'oil, wine',
    'рыба': 'fish',
    'пища без масла': 'no oil',
    'сухоядение': 'dry eating',
    'полное воздержание от пищи': 'no food',
    'хлеб, овощи и вино': 'bread, vegetables, wine',
    'хлеб и вода': 'bread and water',
    'рыбная икра': 'caviar',
    'пища с растительным маслом после вечерни': 'food with oil after Vespers',
  };

  /// Translates a Russian fast string ("Петров пост (рыба).", "Поста нет.") into
  /// English ROCOR usage, keeping the meal degree the stored MP grid supplies.
  /// Unknown seasons/degrees fall back to the Russian (the app-wide RU fallback),
  /// so a new upstream phrasing degrades to Russian rather than to a blank.
  static String translateFast(String ru) {
    final t = ru.trim();
    if (t.isEmpty || t == '#') return '';
    final noDot = t.endsWith('.') ? t.substring(0, t.length - 1) : t;
    // The Cheesefare "no meat" relaxation carries its qualifier in parentheses
    // as part of the season phrase, not as a meal degree.
    if (noDot.contains('воздержание от мяса')) {
      return 'No fast (abstinence from meat).';
    }
    final open = noDot.indexOf('(');
    final season = (open >= 0 ? noDot.substring(0, open) : noDot).trim();
    final seasonEn = _fastSeasonEn[season] ?? season;
    if (open < 0) return '$seasonEn.';
    final close = noDot.lastIndexOf(')');
    final degree = noDot.substring(open + 1, close >= 0 ? close : noDot.length).trim();
    final degreeEn = _fastDegreeEn[degree] ?? degree;
    return '$seasonEn ($degreeEn).';
  }

  /// Adjusts a Russian fast string for a **lay** audience by dropping the strict
  /// **сухоядение** (xerophagy) degree — the monastic no-allowance floor that
  /// laypeople do not keep. A day whose only degree is сухоядение shows the
  /// season alone ("Великий пост (сухоядение)." → "Великий пост."); a day that
  /// also carries a real allowance keeps it ("Петров пост (сухоядение/масло)." →
  /// "Петров пост (масло)."). Every other degree — масло/вино, рыба, икра, полное
  /// воздержание, пища без масла — is left untouched. Display-only: the parsed
  /// [FastDegree] (and so the calendar tint) is unchanged. Apply before
  /// [translateFast] so English drops "dry eating" the same way.
  static String layFast(String ruFast) {
    final t = ruFast.trim();
    final open = t.indexOf('(');
    if (open < 0) return ruFast;
    final close = t.indexOf(')', open);
    if (close < 0) return ruFast;
    final tail = t.substring(close + 1); // the trailing "." (or empty)
    final kept = t
        .substring(open + 1, close)
        .split('/')
        .map((p) => p.trim())
        .where((p) => p.toLowerCase() != 'сухоядение')
        .toList();
    final season = t.substring(0, open).trim();
    return kept.isEmpty ? '$season$tail' : '$season (${kept.join('/')})$tail';
  }

  static String _fastSeason(DateTime date) {
    final g = _daysBetween(_governingPascha(date), date);
    final n = _daysBetween(_approachingPascha(date), date);
    final m = date.month, day = date.day;
    final wedFri = date.weekday == DateTime.wednesday || date.weekday == DateTime.friday;
    bool md(int mm, int dd) => m == mm && day == dd;

    // Movable fast-free weeks & Great Lent (Pascha-anchored).
    if (n >= -69 && n <= -64) return 'Поста нет'; // week after Publican & Pharisee
    if (n >= -55 && n <= -49) return 'Поста нет (воздержание от мяса)'; // Cheesefare
    if (n >= -48 && n <= -1) return 'Великий пост';
    if (g >= 1 && g <= 6) return 'Поста нет'; // Bright Week
    if (g >= 50 && g <= 56) return 'Поста нет'; // Trinity week + All Saints
    if (g == 0 || g == 49) return 'Поста нет'; // Pascha / Pentecost
    if (g >= 7 && g <= 48) return wedFri ? 'Постный день' : 'Поста нет';

    // Fixed great feasts that lift the Wed/Fri fast.
    if (md(1, 19)) return 'Поста нет'; // Theophany
    // Fixed always-fast feasts (any weekday).
    if (md(9, 11) || md(9, 27)) return 'Постный день'; // Beheading / Exaltation

    // Fixed multi-day fasts. Apostles' fast: from the Monday after All Saints
    // (g>=57) until 11 July inclusive (the eve of Ss Peter & Paul). The start can
    // fall as early as 31 May (when Pascha is 4 April, the earliest possible), so
    // May must be allowed too; g>=57 keeps it from ever catching an earlier May.
    if (g >= 57 && (m == 5 || m == 6 || (m == 7 && day <= 11))) return 'Петров пост';
    if (m == 8 && day >= 14 && day <= 27) return 'Успенский пост';
    if ((m == 11 && day >= 28) || m == 12 || (m == 1 && day <= 6)) {
      return 'Рождественский пост';
    }

    // Svyatki: fast-free 7–17 Jan, with the Theophany-eve fast on the 18th.
    if (md(1, 18)) return 'Постный день';
    if (m == 1 && day >= 7 && day <= 17) return 'Поста нет';

    return wedFri ? 'Постный день' : 'Поста нет';
  }
}
