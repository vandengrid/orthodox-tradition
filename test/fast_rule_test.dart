// The fasting rules setting: the Moscow Patriarchate's official grid or the
// Typikon itself, read from the same stored rows.
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/calendar/fast_degree.dart';
import 'package:orthodox_way/calendar/fast_rule.dart';
import 'package:orthodox_way/calendar/movable_calendar.dart';
import 'package:orthodox_way/data/repository.dart';
import 'package:orthodox_way/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_database.dart';

void main() {
  group('FastRule.typikonLine', () {
    test('reads the bold line after the Typikon marker, spaces collapsed', () {
      const info = 'Календарь постов и трапез на 2026 год взят с сайта …\n\n'
          '*****\n\nНиже дополнительно приводится пост по Типикону, с '
          'дополнительной информацией.\n\n<b>Рождественский пост  (масло).</b>'
          '\n\n<b>Согласно Типикону, …</b>';
      expect(FastRule.typikonLine(info), 'Рождественский пост (масло).');
    });

    test('is null when the text has no Typikon line', () {
      expect(FastRule.typikonLine(''), isNull);
      expect(FastRule.typikonLine('<b>По Уставу, бденная служба.</b>'), isNull);
    });

    test('resolve keeps the grid under mp and when no line is given', () {
      const info = 'Ниже дополнительно приводится пост по Типикону.\n\n'
          '<b>Рождественский пост (масло).</b>';
      // Friday 18 December 2026 = 5 December old style, a great saint.
      final sabbas = DateTime(2026, 12, 18);
      expect(
          FastRule.resolve(
              FastRule.mp, 'Рождественский пост (рыба).', info, sabbas),
          'Рождественский пост (рыба).');
      expect(
          FastRule.resolve(
              FastRule.typikon, 'Рождественский пост (рыба).', info, sabbas),
          'Рождественский пост (масло).');
      expect(FastRule.resolve(FastRule.typikon, 'Поста нет.', '', sabbas),
          'Поста нет.');
    });

    test('a bracketed date keeps the ordinary weekday rule', () {
      String typikon(String line, DateTime date) =>
          FastRule.resolve(FastRule.typikon, line, '', date);
      // Mon 14 Dec 2026 = 1 Dec o.s. [1]: oil in the stored reading, dry eating
      // by the Typikon's own list.
      expect(typikon('Рождественский пост (масло).', DateTime(2026, 12, 14)),
          'Рождественский пост (сухоядение).');
      // Thu 31 Dec 2026 = 18 Dec o.s. [18]: fish -> oil and wine.
      expect(typikon('Рождественский пост (рыба).', DateTime(2026, 12, 31)),
          'Рождественский пост (масло).');
      // Thu 17 Dec 2026 = 4 Dec o.s., St Barbara, in the Typikon's own list:
      // fish stays.
      expect(typikon('Рождественский пост (рыба).', DateTime(2026, 12, 17)),
          'Рождественский пост (рыба).');
      // Sun 20 Dec 2026 = 7 Dec o.s. [7]: a Sunday, unaffected.
      expect(typikon('Рождественский пост (рыба).', DateTime(2026, 12, 20)),
          'Рождественский пост (рыба).');
      // Never laxer: a stricter stored reading stays.
      expect(typikon('Рождественский пост (сухоядение).', DateTime(2026, 12, 31)),
          'Рождественский пост (сухоядение).');
      // Only the Nativity Fast has the bracketed list.
      expect(typikon('Постный день (масло).', DateTime(2026, 12, 14)),
          'Постный день (масло).');
    });
  });

  group('against the shipped database', () {
    setUpAll(() async => TestDatabase.open());
    final repo = Repository.instance;

    // Friday 18 December 2026 (5 December old style, St Sabbas the
    // Sanctified): the official grid allows fish for the vigil; the Typikon
    // allows oil and wine only.
    final sabbas = DateTime(2026, 12, 18);

    test('St Sabbas 2026: fish by the official grid, oil by the Typikon',
        () async {
      final mp = (await repo.dayInfo(sabbas, fastRule: FastRule.mp))!;
      final ty = (await repo.dayInfo(sabbas, fastRule: FastRule.typikon))!;
      expect(mp.fastDegree, FastDegree.fish);
      expect(ty.fastDegree, FastDegree.oil);
      expect(ty.fast, 'Рождественский пост (масло).');
    });

    test('the Typikon keeps сухоядение in the text; the grid shows its own',
        () async {
      // Monday 7 December 2026: «пища без масла» in the official grid,
      // сухоядение by the Typikon.
      final day = DateTime(2026, 12, 7);
      final mp = (await repo.dayInfo(day, fastRule: FastRule.mp))!;
      final ty = (await repo.dayInfo(day, fastRule: FastRule.typikon))!;
      expect(mp.fast, 'Рождественский пост (пища без масла).');
      expect(ty.fast, 'Рождественский пост (сухоядение).');
      expect(ty.fastDegree, FastDegree.dry);
    });

    test('December 2026 by the Typikon: the bracketed weekdays are ordinary',
        () async {
      // The days the Moscow Patriarchate's bracketed dates had relaxed.
      const expected = <int, FastDegree>{
        2: FastDegree.dry, 10: FastDegree.oil, 11: FastDegree.dry,
        14: FastDegree.dry, 16: FastDegree.dry, 23: FastDegree.dry,
        28: FastDegree.dry, 30: FastDegree.oil, 31: FastDegree.oil,
      };
      for (final e in expected.entries) {
        final info = (await repo.dayInfo(DateTime(2026, 12, e.key),
            fastRule: FastRule.typikon))!;
        expect(info.fastDegree, e.value, reason: '12/${e.key}');
      }
      // The official grid is shown exactly as stored.
      final mp14 =
          (await repo.dayInfo(DateTime(2026, 12, 14), fastRule: FastRule.mp))!;
      expect(mp14.fastDegree, FastDegree.fish);
    });

    test('English reads the chosen rule too', () async {
      final ty = (await repo.dayInfo(sabbas,
          lang: 'en', fastRule: FastRule.typikon))!;
      expect(ty.fast, 'Nativity Fast (oil, wine).');
    });

    test('the month grid follows the rule, matching the day header', () async {
      for (final rule in FastRule.options) {
        final fasts =
            await repo.monthFasts(2026, 12, fastRule: rule);
        for (var d = 1; d <= 31; d++) {
          final info =
              (await repo.dayInfo(DateTime(2026, 12, d), fastRule: rule))!;
          expect(fasts[d]!.degree, info.fastDegree, reason: '$rule, 12/$d');
        }
      }
    });

    test('the Typikon is never laxer than the official grid in 2025–2026',
        () async {
      for (final year in [2025, 2026]) {
        for (var month = 1; month <= 12; month++) {
          final mp = await repo.monthFasts(year, month, fastRule: FastRule.mp);
          final ty =
              await repo.monthFasts(year, month, fastRule: FastRule.typikon);
          for (final d in mp.keys) {
            // A fast-free day stays fast-free; otherwise the Typikon degree is
            // the same or stricter (a higher index is stricter).
            if (!mp[d]!.degree.isFast) continue;
            expect(ty[d]!.degree.index, greaterThanOrEqualTo(mp[d]!.degree.index),
                reason: '$year-$month-$d');
          }
        }
      }
    });

    test('outside the stored years both rules give the computed fast',
        () async {
      // Wednesday 18 December 2030: the computed strict floor, сухоядение. The
      // grid rule shows it the lay way (the season alone), the Typikon in full.
      final date = DateTime(2030, 12, 18);
      final mp = (await repo.dayInfo(date, fastRule: FastRule.mp))!;
      final ty = (await repo.dayInfo(date, fastRule: FastRule.typikon))!;
      expect(ty.fastDegree, mp.fastDegree);
      expect(ty.fast, MovableCalendar.fastLabel(date));
      expect(mp.fast, MovableCalendar.layFast(MovableCalendar.fastLabel(date)));
    });
  });

  group('the setting', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SettingsController.instance.resetForTest();
    });

    test('both interface languages default to the Typikon', () async {
      final c = SettingsController.instance;
      await c.setFastRule(FastRule.mp);
      await c.setInterfaceLanguage('en');
      expect(c.fastRule, FastRule.typikon);
      await c.setFastRule(FastRule.mp);
      await c.setInterfaceLanguage('ru');
      expect(c.fastRule, FastRule.typikon);
    });

    test('a choice persists and an unknown stored value falls back', () async {
      final c = SettingsController.instance;
      // The default is the Typikon, so choose the other rule to see a write.
      await c.setFastRule(FastRule.mp);
      expect((await SharedPreferences.getInstance())
          .getString(SettingsController.fastRuleKey), FastRule.mp);
      SharedPreferences.setMockInitialValues(
          {SettingsController.interfaceKey: 'ru',
           SettingsController.fastRuleKey: 'sindarin'});
      await c.load();
      expect(c.fastRule, FastRule.typikon);
    });
  });
}
