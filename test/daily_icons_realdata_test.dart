// Ties the daily-icon selection to the real database: for a spread of dates the
// resolved icon is a real, sensibly-tiered choice — and the whole stored year is
// almost never left on the bare All-Saints fallback.
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/calendar/pascha.dart';
import 'package:orthodox_way/data/daily_icons.dart';
import 'package:orthodox_way/data/repository.dart';

import 'support/test_database.dart';

void main() {
  setUpAll(() async {
    await TestDatabase.open();
  });

  test('the screenshot days resolve to an actual saint icon, not All Saints',
      () async {
    final repo = Repository.instance;
    Future<DailyIcon> iconOf(int m, int d) async {
      final info = (await repo.dayInfo(DateTime(2026, m, d)))!;
      return iconForDay(m, d,
          bigHoliday: info.bigHolidayRu,
          iconHoliday: info.iconHolidayRu,
          holiday: info.holidayRu);
    }

    for (final d in [18, 19, 20]) {
      expect((await iconOf(9, d)).id, isNot(kAllSaintsFallbackId),
          reason: '09/$d should show one of the day\'s saints');
    }
  });

  test('every movable Great Feast day shows its feast icon', () async {
    final expected = {
      'Пасха. Светлое Христово Воскресение': 'feast_pascha',
      'Вход Господень в Иерусалим': 'feast_entry_jerusalem',
      'Вознесение Господне': 'feast_ascension',
      'День Святой Троицы. Пятидесятница': 'feast_pentecost',
    };
    final repo = Repository.instance;
    for (var year = 2022; year <= 2026; year++) {
      final feasts = Pascha.movableGreatFeasts(year);
      for (final e in feasts.entries) {
        final d = e.value;
        final info = (await repo.dayInfo(d))!;
        final icon = iconForDay(d.month, d.day,
            movableFeast: e.key,
            bigHoliday: info.bigHolidayRu,
            iconHoliday: info.iconHolidayRu,
            holiday: info.holidayRu);
        expect(icon.id, expected[e.key],
            reason: '${e.key} on $year-${d.month}-${d.day}');
      }
    }
  });

  test('the generic All-Saints icon is never the fallback (Menaion instead)',
      () async {
    final repo = Repository.instance;
    for (var m = 1; m <= 12; m++) {
      for (var d = 1; d <= 31; d++) {
        final info = await repo.dayInfo(DateTime(2026, m, d));
        if (info == null || info.month != m || info.day != d) continue;
        final icon = iconForDay(m, d,
            bigHoliday: info.bigHolidayRu,
            iconHoliday: info.iconHolidayRu,
            holiday: info.holidayRu);
        expect(icon.id, isNot(kAllSaintsFallbackId),
            reason: '$m/$d must not fall back to the generic All Saints');
      }
    }
  });

  test('across the whole stored year most days get an actual saint icon',
      () async {
    final repo = Repository.instance;
    var menaion = 0;
    var total = 0;
    final menaionIds = kMenaionByMonth.values.toSet();
    for (var m = 1; m <= 12; m++) {
      for (var d = 1; d <= 31; d++) {
        final info = await repo.dayInfo(DateTime(2026, m, d));
        if (info == null || info.month != m || info.day != d) continue;
        total++;
        final icon = iconForDay(m, d,
            bigHoliday: info.bigHolidayRu,
            iconHoliday: info.iconHolidayRu,
            holiday: info.holidayRu);
        if (menaionIds.contains(icon.id)) menaion++;
      }
    }
    expect(total, greaterThan(360));
    // Most days show an actual, CORRECT saint of the day. The rest (~28) have no
    // clean public-domain ORTHODOX painted icon of any of the day's saints —
    // after the faithfulness reviews dropped wrong-namesake / wrong-gender picks,
    // photos, and Western/Catholic art, we show that month's canonical Menaion
    // icon there rather than a wrong or non-Orthodox image.
    expect(menaion, lessThan(95),
        reason: '$menaion/$total days on the Menaion month fallback');
  });
}
