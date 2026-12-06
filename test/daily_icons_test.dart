// The daily-icon data + selection logic: every entry is complete and its asset
// exists, the feast map is consistent, and iconForDay picks the right tier.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/daily_icons.dart';

void main() {
  test('every icon has complete bilingual metadata and a bundled asset', () {
    expect(kDailyIcons, isNotEmpty);
    for (final e in kDailyIcons.entries) {
      final i = e.value;
      expect(i.id, e.key);
      for (final s in [
        i.nameEn, i.nameRu, i.authorEn, i.authorRu, i.dateEn, i.dateRu,
      ]) {
        expect(s.trim(), isNotEmpty, reason: '${i.id} has an empty field');
      }
      expect(i.sourceUrl, startsWith('https://commons.wikimedia.org/'),
          reason: '${i.id} must cite its Commons source');
      expect(i.license.trim(), isNotEmpty,
          reason: '${i.id} must state its licence');
      expect(i.asset, 'assets/icons/${i.id}.webp');
      expect(File(i.asset).existsSync(), isTrue,
          reason: 'missing bundled asset for ${i.id}: ${i.asset}');
    }
  });

  test('every date is a localised pair (no English in ru, no Cyrillic in en)',
      () {
    final cyrillic = RegExp(r'[А-Яа-яЁё]');
    final lowerLatin = RegExp(r'[a-z]'); // Roman-numeral centuries are upper-case
    for (final i in kDailyIcons.values) {
      expect(cyrillic.hasMatch(i.dateEn), isFalse,
          reason: '${i.id} English date has Cyrillic: ${i.dateEn}');
      expect(lowerLatin.hasMatch(i.dateRu), isFalse,
          reason: '${i.id} Russian date has Latin words: ${i.dateRu}');
    }
  });

  test('name/author/date switch on language', () {
    final i = kDailyIcons['feast_annunciation']!;
    expect(i.name('en'), 'Annunciation');
    expect(i.name('ru'), 'Благовещение Пресвятой Богородицы');
    expect(i.author('en'), 'Workshop of Andrei Rublev');
    // Dates are localised pairs: Russian uses «г.»/Roman centuries, English «c.».
    expect(i.date('ru'), '1408 г.');
    expect(i.date('en'), '1408');
    // Any non-English code falls back to Russian.
    expect(i.name('cs'), i.nameRu);
  });

  test('the feast map is consistent and the fallbacks exist', () {
    expect(kFeastIconByMmdd.values.toSet().length, kFeastIconByMmdd.length,
        reason: 'no two dates should point at the same feast id');
    for (final id in kFeastIconByMmdd.values) {
      expect(kDailyIcons.containsKey(id), isTrue, reason: 'unknown feast id $id');
    }
    expect(kDailyIcons.containsKey(kTheotokosFallbackId), isTrue);
    expect(kDailyIcons.containsKey(kAllSaintsFallbackId), isTrue);
  });

  test('the four movable Great Feasts have icons and win by name', () {
    expect(kMovableFeastIconByName.keys.toSet(), {
      'Пасха. Светлое Христово Воскресение',
      'Вход Господень в Иерусалим',
      'Вознесение Господне',
      'День Святой Троицы. Пятидесятница',
    });
    for (final id in kMovableFeastIconByName.values) {
      expect(kDailyIcons.containsKey(id), isTrue, reason: 'missing $id');
    }
    // Pascha's icon wins over everything else that day (even a great saint).
    final saintCell = '<a href="activity-run://Host?id=1860">x</a>';
    expect(
        iconForDay(4, 12,
                movableFeast: 'Пасха. Светлое Христово Воскресение',
                bigHoliday: saintCell)
            .id,
        'feast_pascha');
    // With no movable feast named, the day resolves normally.
    expect(
        iconForDay(4, 12, movableFeast: '', bigHoliday: saintCell).id,
        'saint_nicholas');
  });

  test('a bold <b> principal wins over an earlier plain saint', () {
    // Joel (1610) is listed first but plain; St John of Rila (1243) is the
    // day's bold leading commemoration — its icon must win.
    const cell = '• Прор. <a href="activity-run://Host?id=1610">Иоиля</a>\n'
        '<b>• Перенесение мощей прп. '
        '<a href="activity-run://Host?id=1243">Иоанна Рыльского</a></b>';
    expect(iconForDay(11, 1, bigHoliday: cell).id, 'saint_john_rila');
    expect(activityIdForDay(11, 1, bigHoliday: cell), 1243);
    // A bold Theotokos principal (the Kazan icon) also wins from big_holiday.
    const kazan = '<b><FONT COLOR=RED>'
        '<a href="activity-run://Host?id=1623">Казанская</a></FONT></b>';
    expect(iconForDay(11, 4, bigHoliday: kazan).id, 'theotokos_the_kazan');
    // No bold span: the first plain curated saint wins as before.
    expect(activityIdForDay(11, 1, bigHoliday: cell.replaceAll(RegExp(r'</?b>'), '')),
        1610);
  });

  test('the monthly Menaion fallback covers all 12 months', () {
    expect(kMenaionByMonth.keys.toSet(),
        {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12});
    for (final id in kMenaionByMonth.values) {
      expect(kDailyIcons.containsKey(id), isTrue, reason: 'unknown menaion $id');
    }
  });

  test('every saint/Theotokos activity id maps to an existing icon', () {
    for (final id in kSaintIconByActivityId.values) {
      expect(kDailyIcons.containsKey(id), isTrue, reason: 'unknown saint id $id');
    }
    expect(kTheotokosIconByActivityId, isNotEmpty);
    for (final id in kTheotokosIconByActivityId.values) {
      expect(kDailyIcons.containsKey(id), isTrue,
          reason: 'unknown Theotokos id $id');
    }
  });

  test('tier 3 shows the specific named Theotokos icon; no generic fallback',
      () {
    // Pick any curated Theotokos id and confirm it wins tier 3.
    final entry = kTheotokosIconByActivityId.entries.first;
    final cell = '<a href="activity-run://Host?id=${entry.key}">name</a>';
    expect(iconForDay(6, 3, iconHoliday: cell).id, entry.value);
    // An UNcurated Theotokos-icon day does NOT show a mismatched Vladimir icon;
    // with no day-saint either, it falls through to the month's Menaion.
    final uncurated = '<a href="activity-run://Host?id=999999">name</a>';
    expect(iconForDay(6, 3, iconHoliday: uncurated).id, kMenaionByMonth[6]);
  });

  group('iconForDay tiers', () {
    // A cell as stored: an activity-run link carrying the saint-life id.
    String cell(int id) => '<a href="activity-run://Host?id=$id">name</a>';

    // A curated Theotokos id, to make a day a specific-Theotokos day.
    final theoId = kTheotokosIconByActivityId.entries.first;

    test('tier 1: a fixed Great Feast wins over everything on its date', () {
      // 09/27 Exaltation — also carries John Chrysostom (id 1402).
      expect(iconForDay(9, 27, bigHoliday: cell(1402)).id, 'feast_exaltation');
      expect(iconForDay(1, 7).id, 'feast_nativity');
    });

    test('tier 2: a curated great saint in big_holiday beats the Theotokos tier',
        () {
      // St Nicholas (1860) wins even when the day also names a Theotokos icon.
      expect(
          iconForDay(12, 19,
                  bigHoliday: cell(1860), iconHoliday: cell(theoId.key))
              .id,
          'saint_nicholas');
      // The first curated saint in document order wins.
      expect(iconForDay(5, 3, bigHoliday: '${cell(99999)} ${cell(65)}').id,
          'saint_seraphim');
    });

    test('tier 3: a specific Theotokos icon beats a tier-4 day-saint', () {
      // Mary of Egypt (512) in holiday, but the named Theotokos icon wins.
      expect(
          iconForDay(4, 14,
                  iconHoliday: cell(theoId.key), holiday: cell(512))
              .id,
          theoId.value);
    });

    test('tier 4: a curated saint only in holiday', () {
      expect(iconForDay(4, 14, holiday: cell(512)).id, 'saint_mary_egypt');
    });

    test('tier 5: a day with no curated saint falls back to the month Menaion',
        () {
      expect(iconForDay(6, 3).id, kMenaionByMonth[6]);
      // An uncurated saint id does not match anything specific.
      expect(iconForDay(6, 3, bigHoliday: cell(99999)).id, kMenaionByMonth[6]);
      // A different month gets a different Menaion icon.
      expect(iconForDay(11, 3).id, kMenaionByMonth[11]);
      expect(iconForDay(6, 3).id, isNot(iconForDay(11, 3).id));
    });
  });
}
