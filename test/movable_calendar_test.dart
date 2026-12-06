// The movable-calendar engine (lib/calendar/movable_calendar.dart) computes the
// week label + tone and the fast season for any year, so the calendar never runs
// out once the precomputed per-year columns end. This test proves the
// computation against the bundled DB's stored 2022-2026 columns: the tone is
// exact, the week number + period is exact (bar one upstream typo), and the fast
// season is ±exact (one upstream inconsistency). It also proves out-of-window
// years (2030) compute non-empty content instead of clamping.
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/calendar/fast_degree.dart';
import 'package:orthodox_way/calendar/movable_calendar.dart';
import 'package:orthodox_way/calendar/pascha.dart';
import 'package:orthodox_way/data/database.dart';
import 'package:orthodox_way/data/repository.dart';

import 'support/test_database.dart';

void main() {
  final repo = Repository.instance;
  setUpAll(() async => TestDatabase.open());

  // Parse the "Глас N-й" tone out of a stored r{year} string.
  int? storedTone(String s) {
    final m = RegExp(r'Глас (\d+)-').firstMatch(s);
    return m == null ? null : int.parse(m.group(1)!);
  }

  // Parse (kind, number, period) out of an ordinary numbered week label.
  ({String kind, int num, String period})? core(String s) {
    final m = RegExp(
      r'(Неделя|Седмица) (\d+)-\S* (по Пасхе|по Пятидесятнице|Великого поста)',
    ).firstMatch(s);
    return m == null
        ? null
        : (kind: m.group(1)!, num: int.parse(m.group(2)!), period: m.group(3)!);
  }

  // The season prefix of a fast string (drop the meal-degree parenthetical and
  // the trailing full stop) — this is what the computed value can match.
  String seasonOf(String s) {
    final paren = s.indexOf('(');
    // keep "Поста нет (воздержание от мяса)" whole; strip other parentheticals.
    final base = s.contains('мяса') || paren < 0 ? s : s.substring(0, paren);
    return base.replaceAll('.', '').trim();
  }

  // Pull every stored (year, month, day) -> (r, p) once.
  Future<List<Map<String, Object?>>> storedDays() async {
    final db = AppDatabase.instance.db;
    final out = <Map<String, Object?>>[];
    for (var y = 2022; y <= 2026; y++) {
      final rows = await db.query('data_calendar',
          columns: ['month', 'day', 'r$y', 'p$y']);
      for (final r in rows) {
        final month = r['month'] as int, day = r['day'] as int;
        // data_calendar has a 29 February row; skip it in non-leap years.
        if (month == 2 && day == 29 && DateTime(y, 3, 0).day != 29) continue;
        out.add({
          'date': DateTime(y, month, day),
          'r': (r['r$y'] as String?) ?? '',
          'p': (r['p$y'] as String?) ?? '',
        });
      }
    }
    return out;
  }

  group('tone (глас) is computed exactly for 2022-2026', () {
    test('every stored tone matches the computed tone', () async {
      final days = await storedDays();
      final mismatches = <String>[];
      var checked = 0;
      for (final d in days) {
        final date = d['date'] as DateTime;
        final st = storedTone(d['r'] as String);
        if (st == null) continue; // Pascha / a few Bright-week rows carry no tone
        checked++;
        if (MovableCalendar.tone(date) != st) {
          mismatches.add('${date.toIso8601String()} stored=$st '
              'computed=${MovableCalendar.tone(date)}');
        }
      }
      expect(checked, greaterThan(1700));
      expect(mismatches, isEmpty, reason: mismatches.take(10).join('\n'));
    });
  });

  group('week number + period is computed exactly for 2022-2026', () {
    test('the only core mismatch is the known upstream typo', () async {
      final days = await storedDays();
      final mismatches = <String>[];
      var checked = 0;
      for (final d in days) {
        final date = d['date'] as DateTime;
        final st = core(d['r'] as String);
        if (st == null) continue; // named Sundays without a "по X" core
        checked++;
        final got = core(MovableCalendar.weekLabel(date));
        if (got == null ||
            got.kind != st.kind ||
            got.num != st.num ||
            got.period != st.period) {
          mismatches.add('${date.toIso8601String()} '
              'stored=${st.kind} ${st.num} ${st.period} '
              'computed=${got == null ? "—" : "${got.kind} ${got.num} ${got.period}"}');
        }
      }
      expect(checked, greaterThan(1500));
      // 2024-10-27 is a data typo (stored "20-я"; the surrounding Sundays are 17
      // then 19, so the correct value is 18-я, which the engine computes).
      final allowed = {'2024-10-27'};
      final unexpected = mismatches
          .where((m) => !allowed.any((a) => m.startsWith(a)))
          .toList();
      expect(unexpected, isEmpty, reason: unexpected.take(10).join('\n'));
    });
  });

  group('fast season is computed ±exactly for 2022-2026', () {
    test('at most one row disagrees (an upstream inconsistency)', () async {
      final days = await storedDays();
      final mismatches = <String>[];
      for (final d in days) {
        final date = d['date'] as DateTime;
        final want = seasonOf(d['p'] as String);
        final got = seasonOf(MovableCalendar.fastLabel(date));
        if (want != got) {
          mismatches.add('${date.toIso8601String()} stored="$want" computed="$got"');
        }
      }
      // 2025-09-11 (Beheading of St John) is spelled "Поста нет" in the upstream
      // data though it is a fast day; the engine (correctly) says "Постный день".
      final allowed = {'2025-09-11'};
      final unexpected = mismatches
          .where((m) => !allowed.any((a) => m.startsWith(a)))
          .toList();
      expect(unexpected, isEmpty, reason: unexpected.take(15).join('\n'));
    });
  });

  group('spot checks and the exact canonical wording', () {
    test('a Saturday and its Sunday after Pentecost, 2026', () {
      expect(MovableCalendar.weekLabel(DateTime(2026, 9, 12)),
          'Седмица 15-я по Пятидесятнице. Глас 5-й');
      expect(MovableCalendar.weekLabel(DateTime(2026, 9, 13)),
          'Неделя 15-я по Пятидесятнице. Глас 6-й');
    });
    test('Pascha 2026 has no tone; Bright Monday cycles', () {
      expect(MovableCalendar.tone(DateTime(2026, 4, 12)), isNull); // Pascha
      expect(MovableCalendar.tone(DateTime(2026, 4, 13)), 2); // Bright Monday
    });
  });

  group('computed out-of-window years match the Azbuka oracle (2027/2028)', () {
    // Anchored to azbyka.ru's published calendars for 2027 & 2028 (verified in
    // research/azbuka_calendar/) — an oracle independent of our own DB, so this
    // proves the actual purpose of the engine, not just 2022-2026 reproduction.
    // Season only — the meal-degree parenthetical fastLabel now appends is
    // stripped (via the top-level seasonOf), so these classify by period.
    String season(DateTime d) => seasonOf(MovableCalendar.fastLabel(d));

    test('Pascha dates are computed correctly', () {
      expect(Pascha.easter(2027), DateTime(2027, 5, 2));
      expect(Pascha.easter(2028), DateTime(2028, 4, 16));
      expect(MovableCalendar.tone(DateTime(2027, 5, 2)), isNull);
      expect(MovableCalendar.weekLabel(DateTime(2027, 5, 2)), contains('Пасха'));
    });

    test('All Saints 2027 is Неделя 1 по Пятидесятнице, tone 8', () {
      final d = DateTime(2027, 6, 27); // azbyka: "Неделя 1-я по Пятидесятнице, Всех святых"
      expect(MovableCalendar.tone(d), 8);
      expect(MovableCalendar.weekLabel(d), contains('Неделя 1-я по Пятидесятнице'));
      expect(MovableCalendar.weekLabel(d), contains('Всех святых'));
      // the Sunday after resumes the cycle at tone 1
      expect(MovableCalendar.tone(DateTime(2027, 7, 4)), 1);
    });

    test('the four fasts start on the right day in 2027/2028', () {
      expect(season(DateTime(2027, 11, 28)), 'Рождественский пост'); // azbyka: Начало
      expect(season(DateTime(2027, 11, 27)), isNot('Рождественский пост')); // eve
      expect(season(DateTime(2028, 2, 28)), 'Великий пост'); // Clean Monday 2028
      expect(season(DateTime(2028, 2, 27)), isNot('Великий пост')); // Прощёное
      expect(season(DateTime(2027, 6, 28)), 'Петров пост'); // Mon after All Saints
      expect(season(DateTime(2027, 7, 11)), 'Петров пост'); // last day
      expect(season(DateTime(2027, 7, 12)), isNot('Петров пост')); // Peter & Paul
    });

    test('Apostles\' fast is caught when it starts on 31 May (Pascha = 4 Apr)',
        () {
      // Pascha 1915 & 2010 fall on 4 April, the earliest possible, so the fast
      // begins 31 May — the boundary a month-gated check silently drops.
      expect(Pascha.easter(2010), DateTime(2010, 4, 4));
      expect(season(DateTime(2010, 5, 31)), 'Петров пост');
    });
  });

  group('English rendering (ROCOR usage)', () {
    test('ordinary weeks after Pentecost, Sunday vs weekday', () {
      expect(MovableCalendar.weekLabel(DateTime(2026, 9, 13), lang: 'en'),
          '15th Sunday after Pentecost. Tone 6');
      expect(MovableCalendar.weekLabel(DateTime(2026, 9, 12), lang: 'en'),
          '15th Week after Pentecost. Tone 5');
    });

    test('the principal named days', () {
      String en(DateTime d) => MovableCalendar.weekLabel(d, lang: 'en');
      expect(en(DateTime(2026, 4, 12)), 'Pascha. The Bright Resurrection of Christ.');
      expect(en(DateTime(2026, 4, 19)), contains('Antipascha (Thomas Sunday)')); // Pascha+7
      expect(en(DateTime(2026, 4, 19)), startsWith('2nd Sunday after Pascha.'));
      expect(en(DateTime(2026, 6, 7)),
          '1st Sunday after Pentecost. Sunday of All Saints. Tone 8'); // Pascha+56
      expect(en(DateTime(2026, 3, 1)), startsWith('1st Sunday of Great Lent.')); // Pascha-42
      // Palm Sunday and Holy Week still carry the continuing tone, as in the DB.
      expect(en(DateTime(2026, 4, 5)),
          startsWith('The Entry of the Lord into Jerusalem (Palm Sunday).')); // Pascha-7
      expect(en(DateTime(2026, 4, 10)), startsWith('Great and Holy Friday.')); // Pascha-2
      expect(en(DateTime(2026, 4, 13)), startsWith('Bright Week. Bright Monday.')); // Pascha+1
    });

    test('fast translation keeps the meal degree (ROCOR wording)', () {
      expect(MovableCalendar.translateFast('Поста нет.'), 'No fast.');
      expect(MovableCalendar.translateFast('Постный день.'), 'Fast day.');
      expect(MovableCalendar.translateFast('Петров пост (рыба).'),
          "Apostles' Fast (fish).");
      expect(MovableCalendar.translateFast('Великий пост (пища без масла).'),
          'Great Lent (no oil).');
      expect(MovableCalendar.translateFast('Рождественский пост (масло).'),
          'Nativity Fast (oil, wine).');
      expect(MovableCalendar.translateFast('Поста нет (воздержание от мяса).'),
          'No fast (abstinence from meat).');
      // Unknown phrasing falls back to Russian rather than blanking.
      expect(MovableCalendar.translateFast('Какой-то пост.'), 'Какой-то пост.');
    });

    test('dayInfo returns English week & fast when lang=en, RU otherwise',
        () async {
      final en = await repo.dayInfo(DateTime(2026, 9, 13), lang: 'en');
      expect(en!.week, '15th Sunday after Pentecost. Tone 6');
      expect(en.fast, isNot(contains('пост'))); // translated, no Cyrillic fast word
      final ru = await repo.dayInfo(DateTime(2026, 9, 13), lang: 'ru');
      expect(ru!.week, 'Неделя 15-я по Пятидесятнице. Глас 6-й');
      // a computed (out-of-window) year is English too
      final future = await repo.dayInfo(DateTime(2030, 6, 30), lang: 'en');
      expect(future!.week, contains('after Pentecost'));
      expect(future.week, contains('Tone'));
    });
  });

  group('the calendar never runs out (out-of-window years compute)', () {
    test('dayInfo for 2030 returns computed week & fast, not blank', () async {
      final info = await repo.dayInfo(DateTime(2030, 9, 13));
      expect(info, isNotNull);
      expect(info!.week, isNotEmpty);
      expect(info.week, contains('Глас'));
      expect(info.fast, isNotEmpty);
      // Computed fasts carry the disclosure note, not the stored MP source.
      expect(info.fastInfo, contains('подвижному кругу'));
    });

    test('monthFasts for a future year is fully populated', () async {
      final fasts = await repo.monthFasts(2030, 3); // March 2030
      expect(fasts.length, 31);
      expect(fasts.values.any((f) => f.period.isNotEmpty), isTrue);
    });

    test('a stored year still uses the DB column verbatim (override wins)',
        () async {
      final info = await repo.dayInfo(DateTime(2026, 9, 12));
      expect(info!.week, 'Седмица 15-я по Пятидесятнице. Глас 5-й');
      // stored fast info cites the Moscow Patriarchate grid, not the computed note
      expect(info.fastInfo, contains('Московской Патриархии'));
    });

    test('Pascha day shows the feast, not the DB sentinel "#"', () async {
      // The stored r{year} cell on Pascha is '#'; dayInfo must fall through to
      // the computed label so the day view never renders a bare "#".
      final info = await repo.dayInfo(DateTime(2026, 4, 12)); // Pascha 2026
      expect(info!.week, isNot('#'));
      expect(info.week, contains('Пасха'));
    });
  });

  // The computed meal degree (out-of-window years). The stored 2022-2026 p{year}
  // grid is the authoritative Moscow Patriarchate oracle, so the computed strict
  // floor is validated against it here — matching exactly on the deterministic
  // Great-Lent arc, and never laxer than it on the weekday floor.
  group('computed meal degree (strict Typikon floor)', () {
    FastDegree computed(DateTime d) =>
        parseFast(MovableCalendar.fastLabel(d)).degree;
    Future<FastDegree> stored(DateTime d) async =>
        parseFast((await repo.dayInfo(d))!.fast).degree;
    // DST-safe day arithmetic: build the calendar date directly rather than
    // adding a Duration, which can drift across a spring-forward on the test
    // host's clock and shift the .day by one (the production _daysBetween is
    // already DST-safe via UTC midnights).
    DateTime off(DateTime p, int n) => DateTime(p.year, p.month, p.day + n);

    test('the Great-Lent arc fixed points match the stored grid every year',
        () async {
      // Clean Monday, Lazarus Sat, Palm Sun, Great Thu/Fri/Sat — the days whose
      // degree is fixed by the movable cycle, identical across 2022-2026.
      for (var y = 2022; y <= 2026; y++) {
        final p = Pascha.easter(y);
        for (final n in const [-48, -8, -7, -3, -2, -1]) {
          final d = off(p, n);
          expect(computed(d), await stored(d), reason: 'year $y, Pascha$n');
        }
      }
    });

    test('Lazarus Saturday is caviar and Palm Sunday fish (label, incl. 2027/28)',
        () {
      for (var y = 2022; y <= 2028; y++) {
        final p = Pascha.easter(y);
        expect(MovableCalendar.fastLabel(off(p, -8)),
            contains('рыбная икра'), reason: 'Lazarus Saturday $y');
        expect(MovableCalendar.fastLabel(off(p, -7)),
            contains('(рыба)'), reason: 'Palm Sunday $y');
      }
    });

    test('computed Lent: weekends oil, weekdays xerophagy, never laxer than grid',
        () async {
      // The core receipt: across the whole Lenten arc of all five stored years,
      // the computed degree is NEVER laxer than the authoritative MP grid (it is
      // the strict floor). Plus the deterministic shape: non-feast weekends oil,
      // weekdays сухоядение. The grid's own feast relaxations (a polyeleos saint
      // lifting a weekday to oil/fish) make it *laxer* than our floor — which is
      // exactly what stays the DB's job, and never the other way round.
      for (var y = 2022; y <= 2026; y++) {
        final p = Pascha.easter(y);
        for (var n = -47; n <= -2; n++) {
          final d = off(p, n);
          // Never laxer than the official grid (computed at least as strict).
          expect(computed(d).index, greaterThanOrEqualTo((await stored(d)).index),
              reason: 'computed laxer than the MP grid at $y Pascha$n');
          if (const [-8, -7, -3, -2, -1].contains(n)) continue; // the specials
          final weekend = d.weekday == DateTime.saturday ||
              d.weekday == DateTime.sunday;
          expect(computed(d), weekend ? FastDegree.oil : FastDegree.dry,
              reason: 'computed shape wrong at $y Pascha$n');
        }
      }
    });

    test('the out-of-window bug is fixed: 2027 Lent is strict, not oil+wine',
        () async {
      final p = DateTime(2027, 5, 2); // Pascha 2027
      // A Lenten weekday (Thursday, Pascha-31) — the exact "Масло, вино" bug.
      final weekday = (await repo.dayInfo(off(p, -31)))!;
      expect(weekday.fastDegree, FastDegree.dry,
          reason: 'a Lenten weekday must be сухоядение');
      expect(weekday.fastDegree, isNot(FastDegree.oil),
          reason: 'the old default wrongly showed oil+wine here');
      // Lay display: the strict сухоядение floor is hidden, so the shown line is
      // the season alone (the degree/tint above is still dry).
      expect(weekday.fast, 'Великий пост.');
      expect(weekday.fast, isNot(contains('сухоядение')));
      // A Lenten Saturday relaxes to oil.
      final sat = (await repo.dayInfo(off(p, -29)))!;
      expect(sat.fastDegree, FastDegree.oil);
      // Great Friday is a total fast.
      final greatFri = (await repo.dayInfo(off(p, -2)))!;
      expect(greatFri.fastDegree, FastDegree.total);
    });

    test('a fast-free / no-meat season carries no degree parenthetical', () {
      final p = DateTime(2027, 5, 2);
      // Bright Week (Pascha+3) is fully fast-free.
      expect(MovableCalendar.fastLabel(off(p, 3)), 'Поста нет.');
      // Cheesefare week (Pascha-52) keeps its own no-meat parenthetical, no degree.
      expect(MovableCalendar.fastLabel(off(p, -52)),
          'Поста нет (воздержание от мяса).');
    });

    group('layFast hides the strict сухоядение floor (lay display)', () {
      test('a сухоядение-only day drops to the season alone', () {
        expect(MovableCalendar.layFast('Великий пост (сухоядение).'),
            'Великий пост.');
        expect(MovableCalendar.layFast('Постный день (сухоядение).'),
            'Постный день.');
      });

      test('an allowance paired with сухоядение keeps the allowance', () {
        expect(MovableCalendar.layFast('Петров пост (сухоядение/масло).'),
            'Петров пост (масло).');
        expect(MovableCalendar.layFast('Постный день (сухоядение/рыба).'),
            'Постный день (рыба).');
      });

      test('other degrees and season-only strings are untouched', () {
        for (final s in const [
          'Постный день (масло).',
          'Петров пост (рыба).',
          'Великий пост (рыбная икра).',
          'Великая Пятница (полное воздержание от пищи).',
          'Поста нет.',
          'Поста нет (воздержание от мяса).',
        ]) {
          expect(MovableCalendar.layFast(s), s);
        }
      });

      test('English drops "dry eating" too, keeping any allowance', () {
        expect(
            MovableCalendar.translateFast(
                MovableCalendar.layFast('Великий пост (сухоядение).')),
            'Great Lent.');
        expect(
            MovableCalendar.translateFast(
                MovableCalendar.layFast('Петров пост (сухоядение/рыба).')),
            "Apostles' Fast (fish).");
      });
    });
  });
}
