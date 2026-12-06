import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/database.dart';
import 'package:orthodox_way/data/gospel_reading.dart';
import 'package:orthodox_way/data/readings_format.dart';
import 'package:orthodox_way/data/readings_labels_en.dart';

import 'support/test_database.dart';

// 4 Dec 2026 (Entry of the Theotokos), verbatim from gr2026.
const _dec4 = 'Утр.-\n'
    '<a href="activity-run://GospelReadingActivityHost?name=Лк.,I:39-49,56">Лк., 4 зач., I, 39-49, 56.</a>\n'
    '\n'
    'Лит.-\n'
    '<a href="activity-run://GospelReadingActivityHost?name=Евр.,IX:1-7">Евр., 320 зач., IX, 1-7.</a>\n'
    '<a href="activity-run://GospelReadingActivityHost?name=Лк.,X:38-42;XI:27-28">Лк., 54 зач., X, 38-42; XI, 27-28.</a>\n'
    '\n'
    'На трапезе разрешается рыба.';

final _cyrillic = RegExp('[А-Яа-яЁё]');
final _link = RegExp(
    r'<a href="activity-run://GospelReadingActivityHost\?name=([^"]*)">(.*?)</a>',
    dotAll: true);

void main() {
  group('citation', () {
    String? en(String name) => ReadingsFormat.citation(name, lang: 'en');

    test('full book name, Arabic chapters, no pericope number', () {
      expect(en('Лк.,I:39-49,56'), 'Luke 1:39-49, 56');
      expect(en('Евр.,IX:1-7'), 'Hebrews 9:1-7');
      expect(en('Лк.,X:38-42;XI:27-28'), 'Luke 10:38-42; 11:27-28');
    });

    test('cross-chapter ranges, numbered and multi-word books', () {
      expect(en('Мф.,X:32-XI:1'), 'Matthew 10:32-11:1');
      expect(en('1 Кор.,XII:27-31'), '1 Corinthians 12:27-31');
      expect(en('Прем. Солом.,III:1-9'), 'Wisdom of Solomon 3:1-9');
      expect(en('Пс.,L:3'), 'Psalms 50:3');
    });

    test('Russian is returned exactly as stored', () {
      expect(ReadingsFormat.citation('Лк.,I:39-49,56', lang: 'ru'),
          'Лк.,I:39-49,56');
    });

    test('an unparseable citation is null, never a guess', () {
      expect(en(''), isNull);
      expect(en('Лк.'), isNull);
      expect(en('Неизв.,I:1'), isNull);
      expect(en('Лк.,1:2'), isNull);
      expect(en('Лк.,I:a-b'), isNull);
    });
  });

  group('localizeCitations', () {
    test('rewrites the link text, keeps every href and the rubrics', () {
      final out = ReadingsFormat.localizeCitations(_dec4, lang: 'en');
      expect(out, contains('>Luke 1:39-49, 56</a>'));
      expect(out, contains('>Hebrews 9:1-7</a>'));
      expect(out, contains('>Luke 10:38-42; 11:27-28</a>'));
      expect(_link.allMatches(out).map((m) => m[1]),
          _link.allMatches(_dec4).map((m) => m[1]));
      expect(out, startsWith('Утр.-\n'));
      expect(out, contains('\nЛит.-\n'));
    });

    test('keeps a footnote star and a continuing comma', () {
      const star = '<a href="activity-run://GospelReadingActivityHost?name=Мф.,XXV:1-13">Мф., 104 зач., XXV, 1-13*.</a>';
      const comma = '<a href="activity-run://GospelReadingActivityHost?name=Мф.,XXV:1-13">Мф., 104 зач., XXV, 1-13,</a>';
      expect(ReadingsFormat.localizeCitations(star, lang: 'en'),
          contains('>Matthew 25:1-13*</a>'));
      expect(ReadingsFormat.localizeCitations(comma, lang: 'en'),
          contains('>Matthew 25:1-13,</a>'));
    });

    test('a description link with a plain citation gets the English book', () {
      const ot = '<a href="activity-run://DescriptionHolyActivityHost?id=3876">'
          'Иер. 11:18–23; 12:1–5, 9–11, 14–15</a>';
      const jonah = '<a href="activity-run://DescriptionHolyActivityHost?id=1">Ион. 1:1–16</a>';
      const title = '<a href="activity-run://DescriptionHolyActivityHost?id=1990">'
          'Особенности богослужения в Великий Четверг</a>';
      expect(ReadingsFormat.localizeCitations(ot, lang: 'en'),
          contains('>Jeremiah 11:18–23; 12:1–5, 9–11, 14–15</a>'));
      expect(ReadingsFormat.localizeCitations(jonah, lang: 'en'),
          contains('>Jonah 1:1–16</a>'));
      // an article title is translated (the article it opens stays Russian)
      expect(ReadingsFormat.localizeCitations(title, lang: 'en'),
          contains('>Features of the services of Great Thursday</a>'));
      expect(ReadingsFormat.localizeCitations(title, lang: 'en'),
          contains('DescriptionHolyActivityHost?id=1990'));
      expect(ReadingsFormat.localizeCitations(ot, lang: 'ru'), ot);
    });

    test('an unparseable link keeps its Russian text', () {
      const odd = '<a href="activity-run://GospelReadingActivityHost?name=???">Лк., ?</a>';
      expect(ReadingsFormat.localizeCitations(odd, lang: 'en'), odd);
    });
  });

  group('stripMealRule', () {
    test('removes a trailing meal-rule line', () {
      final out = ReadingsFormat.stripMealRule(_dec4);
      expect(out, isNot(contains('трапезе')));
      expect(out, endsWith('27-28.</a>'));
    });

    test('removes it mid-text and leaves the next note in place', () {
      const mid = 'Лит.-\n\nНа трапезе разрешается рыба.\r\n'
          'Совершается освящение винограда и плодов.';
      expect(ReadingsFormat.stripMealRule(mid),
          'Лит.-\n\nСовершается освящение винограда и плодов.');
    });

    test('Russian display only strips; links stay Russian', () {
      final out = ReadingsFormat.forDisplay(_dec4, lang: 'ru');
      expect(out, ReadingsFormat.stripMealRule(_dec4));
      expect(out, contains('>Лк., 4 зач., I, 39-49, 56.</a>'));
    });
  });

  group('labels', () {
    String? en(String ru) => ReadingsLabelsEn.translate(ru);

    test('services, hours, Gospels and readings', () {
      expect(en('Утр.-'), 'Matins:');
      expect(en('Лит. -'), 'Liturgy:');
      expect(en('Утр.-Ев. 5-е,'), 'Matins — Gospel 5:');
      expect(en('На веч.:'), 'At Vespers:');
      expect(en('На веч.-Благовещения:'), 'At Vespers — Annunciation:');
      expect(en('На 6-м часе:'), 'At the Sixth Hour:');
      expect(en('на 1-м часе:'), 'at the First Hour:');
      expect(en('На 1-м часе поклонение Кресту.'),
          'At the First Hour, veneration of the Cross.');
      expect(en('3-я паримия:'), 'Reading 3:');
      expect(en('7-е.'), '7.');
    });

    test('ranks, feasts, Sundays and named saints', () {
      expect(en('Свт.:'), 'Hierarch:');
      expect(en('Блгв. кн.:'), 'Right-believing Prince:');
      expect(en('Лит. - Свт.:'), 'Liturgy — Hierarch:');
      expect(en('Лит.-Недели по Богоявлении:'),
          'Liturgy — Sunday after Theophany:');
      expect(en('Субботы пред Рождеством Христовым:'),
          'Saturday before the Nativity of Christ:');
      expect(en('Лит. - Недели 32-й:'),
          'Liturgy — 32nd Sunday after Pentecost:');
      expect(en('Свт. Феофана:'), 'St Theophan:');
      expect(en('или прп. Максима Грека:'), 'or Venerable Maximus the Greek:');
      expect(en('Лит.-Блгв. кн. Александра:'),
          'Liturgy — Right-believing Prince Alexander:');
      expect(en('Вмч. или свв.:'), 'Great Martyr or Saints:');
    });

    test('joiners, weekdays, read-together and footnote stars', () {
      expect(en('а на литургии – чтения дня и преподобного:'),
          'and at the Liturgy – the readings of the day and of the venerable:');
      expect(en('а на литургии - чтения дня, за четверг (под зачало) и святителя:'),
          'and at the Liturgy – the readings of the day, of Thursday '
          '(read together) and of the hierarch:');
      expect(en('Вмч. :'), 'Great Martyr:');
      expect(en('и дня, а Евангелие-святых:'),
          'and of the day, and the Gospel of the saints:');
      expect(en('и за четверг (под зачало):'),
          'and for Thursday (read together):');
      expect(en('- за понедельник и за вторник:'), 'for Monday and Tuesday:');
      expect(en('Ризы**  (под зачало):'), 'Robe (read together)**:');
      expect(en('Литургия Преждеосвященных Даров**.'),
          'Liturgy of the Presanctified Gifts**.');
      expect(en('* См. Типикон, 16 августа.'), '* See the Typikon, 16 August.');
      expect(en('(Недели 29-й)*.'), '(29th Sunday after Pentecost)*.');
      expect(en('в понедельник первыя седмицы'), 'on Monday of the first week');
    });

    test('a long rubric note is not a label: it stays Russian', () {
      expect(en('Совершается освящение винограда и плодов.'), isNull);
      expect(en('Апп.: последи 302 зач.,'), isNull);
    });

    test('the Dec 4 card reads in English around its links', () {
      final out = ReadingsFormat.forDisplay(_dec4, lang: 'en');
      expect(out, startsWith('Matins:\n<a '));
      expect(out, contains('\nLiturgy:\n<a '));
      expect(out.replaceAll(RegExp(r'<a [^>]*>'), '').contains(_cyrillic),
          isFalse);
    });
  });

  group('against the bundled database', () {
    late List<String> cells;
    late Map<int, String> webNames;

    setUpAll(() async {
      await TestDatabase.open();
      final db = AppDatabase.instance.db;
      cells = [
        for (var y = 2022; y <= 2026; y++)
          for (final r in await db.query('data_calendar', columns: ['gr$y']))
            if (r['gr$y'] is String) r['gr$y'] as String,
      ];
      webNames = {
        for (final r in await db.query('bible_en', columns: ['_id', 'name_book']))
          r['_id'] as int: r['name_book'] as String,
      };
    });

    test('the English names are the WEB\'s own, book for book', () {
      expect(ReadingsFormat.bookNamesEn.length,
          GospelReading.bookShortNames.length);
      for (var id = 1; id < ReadingsFormat.bookNamesEn.length; id++) {
        expect(ReadingsFormat.bookNamesEn[id], webNames[id], reason: 'book $id');
      }
    });

    test('every reading link of 2022-2026 renders in English', () {
      var links = 0;
      for (final cell in cells) {
        final out = ReadingsFormat.forDisplay(cell, lang: 'en');
        for (final m in _link.allMatches(out)) {
          links++;
          expect(m[2]!.contains(_cyrillic), isFalse,
              reason: 'still Russian: ${m[0]}');
        }
      }
      expect(links, greaterThan(8000));
    });

    test('every short label of 2022-2026 renders in English', () {
      // A label = a run of text outside the links, on one line, short (the
      // long runs are rubric notes and stay Russian) or a «а на литургии …»
      // joiner. The one known odd line is listed, not hidden.
      const stayRussian = {'Апп.: последи 302 зач.,', '** Типикон, 26 декабря, 5-е «зри».'};
      final missed = <String>{};
      var labels = 0;
      for (final cell in cells) {
        final ru = ReadingsFormat.stripMealRule(cell);
        final text = ru.replaceAll(RegExp(r'<a [^>]*>.*?</a>', dotAll: true), '\n');
        for (final line in text.split('\n')) {
          final t = line.trim();
          if (!t.contains(_cyrillic)) continue;
          if (t.length > 40 && !t.startsWith('а на литургии')) continue;
          if (stayRussian.contains(t)) continue;
          labels++;
          final en = ReadingsLabelsEn.translate(t);
          if (en == null || en.contains(_cyrillic)) missed.add(t);
        }
      }
      expect(missed, isEmpty, reason: missed.join('\n'));
      expect(labels, greaterThan(3500));
    });

    test('the English card has no Russian left at all, any day, both tables',
        () async {
      final db = AppDatabase.instance.db;
      final left = <String>{};
      var cellsSeen = 0;
      for (final table in ['data_calendar', 'data_calendar_leap_year']) {
        final cols = [
          for (final c in await db.rawQuery('PRAGMA table_info($table)'))
            if (RegExp(r'^gr\d{4}$').hasMatch(c['name'] as String)) c['name'] as String,
        ];
        for (final r in await db.query(table, columns: cols)) {
          for (final col in cols) {
            final h = r[col];
            if (h is! String || h.trim().isEmpty) continue;
            cellsSeen++;
            final en = ReadingsFormat.forDisplay(h, lang: 'en');
            // visible text only: tags (and the hrefs inside them) removed
            final visible = en.replaceAll(RegExp(r'<[^>]+>'), ' ');
            for (final line in visible.split('\n')) {
              if (line.contains(_cyrillic)) left.add(line.trim());
            }
          }
        }
      }
      expect(cellsSeen, greaterThan(1800));
      expect(left, isEmpty, reason: left.take(20).join('\n'));
    }, timeout: const Timeout(Duration(minutes: 5)));

    test('only the meal-rule line is removed, every other line survives', () {
      var removed = 0;
      for (final cell in cells) {
        final out = ReadingsFormat.stripMealRule(cell);
        expect(out, isNot(contains('На трапезе разрешается')));
        final kept = cell
            .split('\n')
            .where((l) => !l.contains('На трапезе разрешается'))
            .join('\n')
            .trimRight();
        removed += cell.split('\n').length - kept.split('\n').length;
        expect(out, kept);
      }
      expect(removed, greaterThan(0));
    });
  });
}
