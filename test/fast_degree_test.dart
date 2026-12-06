// Parsing the fast degree out of the `p{year}` column.
//
// Checked against every distinct value in the shipped data, not a fixture: the
// vocabulary is the database's, and a fixture-only test could agree with itself
// while disagreeing with the calendar.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/calendar/fast_degree.dart';
import 'package:orthodox_way/data/database.dart';
import 'package:orthodox_way/data/repository.dart';
import 'package:orthodox_way/theme.dart';

import 'support/test_database.dart';

void main() {
  group('parseFast', () {
    test('empty sentinels mean no fast', () {
      for (final v in [null, '', '   ', '#', '0']) {
        expect(parseFast(v).degree, FastDegree.none, reason: 'value "$v"');
      }
    });

    test('reads each degree', () {
      const cases = <String, FastDegree>{
        'Поста нет.': FastDegree.none,
        'Поста нет (воздержание от мяса).': FastDegree.noMeat,
        'Постный день (рыба).': FastDegree.fish,
        'Великий пост (рыбная икра).': FastDegree.fish,
        'Постный день (масло).': FastDegree.oil,
        'Рождественский пост (пища с растительным маслом после вечерни).':
            FastDegree.oil,
        'Великий пост (хлеб, овощи и вино).': FastDegree.oil,
        'Великий пост (пища без масла).': FastDegree.noOil,
        'Рождественский пост (сухоядение).': FastDegree.dry,
        'Великий пост (полное воздержание от пищи).': FastDegree.total,
      };
      cases.forEach((raw, expected) {
        expect(parseFast(raw).degree, expected, reason: raw);
      });
    });

    test('"без масла" is not read as an oil day', () {
      // The trap: the phrase contains "масла", which is also how oil days are
      // spelled, so order of matching decides this.
      expect(parseFast('Великий пост (пища без масла).').degree,
          FastDegree.noOil);
      expect(parseFast('Постный день (масло).').degree, FastDegree.oil);
    });

    test('"Поста нет (воздержание от мяса)" is not a fast', () {
      final fast = parseFast('Поста нет (воздержание от мяса).');
      expect(fast.degree, FastDegree.noMeat);
      expect(fast.degree.isFast, isFalse,
          reason: 'сплошная седмица is a relaxation, not a fast day');
    });

    test('keeps the period name', () {
      expect(parseFast('Великий пост (масло).').period, 'Великий пост');
      expect(parseFast('Успенский пост (рыба).').period, 'Успенский пост');
      expect(parseFast('Постный день (масло).').period, 'Постный день');
      expect(parseFast('Поста нет.').period, isEmpty);
    });

    test('strictness ordering is the traditional hierarchy', () {
      // Ordering is what the colour ramp encodes, so it is load-bearing.
      expect(
        FastDegree.values.map((d) => d.index).toList(),
        [0, 1, 2, 3, 4, 5, 6],
      );
      expect(FastDegree.fish.index, lessThan(FastDegree.oil.index),
          reason: 'a day when fish is allowed is milder than an oil-only day');
      expect(FastDegree.oil.index, lessThan(FastDegree.noOil.index));
      expect(FastDegree.noOil.index, lessThan(FastDegree.dry.index));
      expect(FastDegree.dry.index, lessThan(FastDegree.total.index));
    });

    // The legend-label length guard now lives in labels_test.dart, over the
    // localized fastDegreeLabel (what actually renders), in every language.
  });

  group('the colour ramp', () {
    testWidgets('darker means stricter, in both themes', (tester) async {
      for (final brightness in Brightness.values) {
        late List<Color?> colors;
        await tester.pumpWidget(MaterialApp(
          theme: buildTheme(brightness),
          home: Builder(builder: (context) {
            colors = FastDegree.values
                .map((d) => fastBarColor(context, d))
                .toList();
            return const SizedBox();
          }),
        ));

        // No bar at all on a non-fasting day.
        expect(colors[FastDegree.none.index], isNull);
        expect(colors[FastDegree.noMeat.index], isNull);

        final opacities = colors
            .whereType<Color>()
            .map((c) => c.a)
            .toList();
        expect(opacities, isNotEmpty);
        for (var i = 1; i < opacities.length; i++) {
          expect(opacities[i], greaterThan(opacities[i - 1]),
              reason: 'the ramp must increase with strictness in '
                  '${brightness.name}');
        }
        // The mildest is still visible.
        expect(opacities.first, greaterThanOrEqualTo(0.4));
      }
    });
  });

  group('against the shipped database', () {
    setUpAll(() async => TestDatabase.open());

    test('every distinct value in 2026 resolves to a degree', () async {
      final rows = await AppDatabase.instance.db
          .query('data_calendar', columns: ['p2026']);
      final distinct = rows
          .map((r) => ((r['p2026'] as String?) ?? '').trim())
          .where((v) => v.isNotEmpty)
          .toSet();

      // Locks the shape of the vocabulary this feature reads.
      expect(distinct, hasLength(21));

      for (final value in distinct) {
        final fast = parseFast(value);
        if (value.toLowerCase().contains('поста нет')) continue;
        expect(fast.degree.isFast, isTrue,
            reason: '"$value" parsed as no fast at all');
        expect(fast.period, isNotEmpty, reason: '"$value" lost its period');
      }
    });

    test('the year has the expected spread of degrees', () async {
      final counts = <FastDegree, int>{};
      for (var month = 1; month <= 12; month++) {
        final fasts = await Repository.instance.monthFasts(2026, month);
        for (final fast in fasts.values) {
          counts[fast.degree] = (counts[fast.degree] ?? 0) + 1;
        }
      }
      // Counted from the data; if these move, the calendar data changed.
      expect(counts[FastDegree.none], 166);
      expect(counts[FastDegree.noMeat], 7);
      expect(counts[FastDegree.fish], 60);
      expect(counts[FastDegree.oil], 84);
      expect(counts[FastDegree.noOil], 46);
      expect(counts[FastDegree.dry], 1);
      expect(counts[FastDegree.total], 2);
      // 29 February exists in the table but not in 2026.
      expect(counts.values.reduce((a, b) => a + b), 366);
    });

    test('the grid and the day header read the same column', () async {
      // Both must agree, or the bar would contradict the header text.
      final fasts = await Repository.instance.monthFasts(2026, 8);
      final info = await Repository.instance.dayInfo(DateTime(2026, 8, 12));
      expect(parseFast(info!.fast).degree, fasts[12]!.degree);
    });
  });
}
