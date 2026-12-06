// Splitting and formatting of the day's troparia.
//
// Checked against the real column rather than only hand-written fixtures: the
// `***` separator and the stanza labels are properties of the shipped data, so a
// fixture-only test could agree with itself while disagreeing with the database.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/database.dart';
import 'package:orthodox_way/data/tropari.dart';
import 'package:orthodox_way/theme.dart';

import 'support/test_database.dart';

void main() {
  group('split', () {
    test('returns nothing for the empty sentinels', () {
      for (final sentinel in ['', '   ', '#', '0']) {
        expect(Tropari.split(sentinel), isEmpty, reason: 'sentinel "$sentinel"');
      }
    });

    test('a blob with no separator is one section, not zero', () {
      // 29 of the 360 days with troparia have no `***`, so this is a normal
      // case; treating it as a failure would silently drop those days.
      final sections = Tropari.split(
          'Мученику Иоанну Воину\r\n\r\nТропарь, глас 4\r\n\r\nТекст.');
      expect(sections, hasLength(1));
      expect(sections.single.title, 'Мученику Иоанну Воину');
      expect(sections.single.body, contains('Тропарь, глас 4'));
      expect(sections.single.body, isNot(contains('Мученику Иоанну Воину')),
          reason: 'the title must not be repeated inside the body');
    });

    test('splits on the separator and takes each first line as the title', () {
      final sections = Tropari.split(
          'Первому\r\n\r\nТропарь, глас 1\r\n\r\nА.\r\n***\r\nВторому\r\n\r\nКондак, глас 2\r\n\r\nБ.');
      expect(sections.map((s) => s.title), ['Первому', 'Второму']);
      expect(sections.first.body, contains('Тропарь'));
      expect(sections.last.body, contains('Кондак'));
    });

    test('a trailing separator does not produce an empty section', () {
      expect(Tropari.split('Одному\r\n\r\nТропарь\r\n***\r\n'), hasLength(1));
    });
  });

  group('labelOf', () {
    test('recognises a bare label and a label with a tone', () {
      expect(Tropari.labelOf('Тропарь'), 'Тропарь');
      expect(Tropari.labelOf('Тропарь, глас 3'), 'Тропарь');
      expect(Tropari.labelOf('Ин тропарь, глас 8'), 'Ин тропарь');
      expect(Tropari.labelOf('Кондак, глас 4'), 'Кондак');
      expect(Tropari.labelOf('Величание'), 'Величание');
    });

    test('prefers the longer label so "Ин тропарь" is not read as "Тропарь"',
        () {
      expect(Tropari.labelOf('Ин кондак, глас 3'), 'Ин кондак');
    });

    test('does not treat a verse as a label', () {
      // Verses carry the `/` stichera markers and run long.
      expect(
          Tropari.labelOf(
              'Сла́ва Отцу́ и Сы́ну,/ и Свято́му Ду́ху,/ и ны́не и при́сно.'),
          isNull);
      expect(Tropari.labelOf('Тропарями украшенный храм'), isNull,
          reason: 'a word that merely starts with a label is not a heading');
    });
  });

  group('toHtml', () {
    const section = TropariSection(
      title: 'Мученику Иоанну Воину',
      body: 'Тропарь, глас 4\n\nТекст тропаря.\n\nВеличание\n\nТекст величания.',
    );

    test('colours the title and the labels in the liturgical accent', () {
      final html = Tropari.toHtml(section);
      // Emits the same markup the rest of the database uses, so the night-theme
      // remap applies without a second colour path.
      expect(html, contains('<FONT COLOR=#aa2c2c><b>Мученику Иоанну Воину</b>'));
      expect(html, contains('<FONT COLOR=#aa2c2c>Тропарь</FONT>, глас 4'));
      expect(html, contains('<FONT COLOR=#aa2c2c>Величание</FONT>'));
    });

    test('leaves the tone outside the accent, as the original app does', () {
      expect(Tropari.toHtml(section), isNot(contains('Тропарь, глас 4</FONT>')));
    });

    test('verses are not coloured', () {
      final html = Tropari.toHtml(section);
      expect(html, contains('Текст тропаря.'));
      expect(html, isNot(contains('<FONT COLOR=#aa2c2c>Текст')));
    });

    test('includeTitle: false omits the heading', () {
      final html = Tropari.toHtml(section, includeTitle: false);
      expect(html, isNot(contains('Мученику Иоанну Воину')));
      expect(html, contains('Тропарь'));
    });

    test('escapes markup characters in the source text', () {
      const risky = TropariSection(title: 'A < B & C', body: 'x > y');
      final html = Tropari.toHtml(risky);
      expect(html, contains('A &lt; B &amp; C'));
      expect(html, contains('x &gt; y'));
    });

    test('the emitted accent is the colour the night remap looks for', () {
      // Guards the pairing: if the remap key ever changes, this fails rather
      // than silently leaving tropari headings at 2.77:1 in night mode.
      final remapped =
          remapContentColors(Tropari.toHtml(section), Brightness.dark);
      expect(remapped, contains(_hex(kLiturgicalRedDark)));
      expect(remapped.toLowerCase(), isNot(contains('aa2c2c')));
    });
  });

  group('against the shipped database', () {
    setUpAll(() async => TestDatabase.open());

    test('every day with troparia splits into titled sections', () async {
      final rows = await AppDatabase.instance.db.query(
        'data_calendar',
        columns: ['month', 'day', 'tropari_kondaki_day'],
      );

      var withTroparia = 0;
      var multiSection = 0;
      for (final row in rows) {
        final raw = (row['tropari_kondaki_day'] as String?) ?? '';
        final sections = Tropari.split(raw);
        if (sections.isEmpty) continue;
        withTroparia++;
        if (sections.length > 1) multiSection++;

        final where = '${row['day']}.${row['month']}';
        for (final section in sections) {
          expect(section.title, isNotEmpty, reason: 'untitled section on $where');
          expect(section.title, isNot(contains(Tropari.separator)),
              reason: 'separator leaked into a title on $where');
          expect(Tropari.labelOf(section.title), isNull,
              reason: 'on $where the title "${section.title}" is a stanza '
                  'label, so the block was split at the wrong line');
        }
      }

      // Locks in the shape of the data this feature is built on.
      expect(withTroparia, 360);
      expect(multiSection, 331);
    });

    test('a known day yields exactly the addressees the original app lists',
        () async {
      final rows = await AppDatabase.instance.db.query(
        'data_calendar',
        columns: ['tropari_kondaki_day'],
        where: 'month = ? AND day = ?',
        whereArgs: [8, 12],
      );
      final sections =
          Tropari.split(rows.single['tropari_kondaki_day'] as String);

      expect(sections.map((s) => s.title), [
        'Апостолам от 70-ти Силу, Силуану, Крискенту, Епенету и Андронику',
        'Мученику Иоанну Воину',
        'Преподобному Анатолию Оптинскому, младшему',
        'Преподобному Герману Соловецкому',
        'Собору Самарских святых',
        'Праведной Ангелине, деспотиссе Сербской',
      ]);
    });
  });
}

String _hex(dynamic color) {
  final value = (color.toARGB32() as int) & 0xFFFFFF;
  return value.toRadixString(16).padLeft(6, '0');
}
