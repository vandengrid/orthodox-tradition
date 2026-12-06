// The "Brenton Septuagint / King James" English Bible (bible_bk/bible_book_bk,
// db v129): Brenton's Septuagint Old Testament + the KJV New Testament, built
// by tool/import_bible_brenton_kjv.py onto the Synodal book ids.
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/content_source.dart';
import 'package:orthodox_way/data/database.dart';
import 'package:orthodox_way/data/gospel_reading.dart';
import 'package:orthodox_way/data/repository.dart';

import 'support/test_database.dart';

const t = 'brenton_kjv';

void main() {
  final repo = Repository.instance;
  late List<String> readingNames;

  setUpAll(() async {
    await TestDatabase.open();
    final db = AppDatabase.instance.db;
    final names = <String>{};
    // Every readings column of both calendar tables (the leap-year table only
    // carries some years).
    for (final table in ['data_calendar', 'data_calendar_leap_year']) {
      final cols = [
        for (final c in await db.rawQuery('PRAGMA table_info($table)'))
          if (RegExp(r'^gr\d{4}$').hasMatch(c['name'] as String)) c['name'] as String,
      ];
      for (final r in await db.query(table, columns: cols)) {
        for (final col in cols) {
          final h = r[col];
          if (h is! String) continue;
          for (final m in RegExp(r'GospelReadingActivityHost\?name=([^"]*)')
              .allMatches(h)) {
            names.add(m[1]!);
          }
        }
      }
    }
    readingNames = names.toList()..sort();
  });

  /// The text of one verse (by its label), or null.
  Future<String?> verse(int book, int chapter, String label) async {
    final text = await repo.bibleChapterText(book, chapter, translation: t);
    if (text == null) return null;
    final m = RegExp('<p>${RegExp.escape(label)} (.*?)\r\n').firstMatch(text);
    return m?[1];
  }

  test('79 books on the Synodal ids, with the WEB\'s English names', () async {
    final bk = await repo.bibleBooks(translation: t);
    final web = await repo.bibleBooks(translation: 'web');
    expect(bk.length, 79);
    expect([for (final b in bk) (b.id, b.name)],
        [for (final b in web) (b.id, b.name)]);
  });

  test('every shared book has the Synodal number of chapters', () async {
    final syn = await repo.bibleBooks(translation: 'synodal');
    for (final b in syn) {
      final s = await repo.bibleChapters(b.id, translation: 'synodal');
      final e = await repo.bibleChapters(b.id, translation: t);
      expect(e.length, s.length, reason: '${b.name} (${b.id})');
    }
  });

  test('the Psalms keep the Septuagint numbering, titles counted as verses',
      () async {
    expect(await verse(19, 50, '3'), startsWith('Have mercy upon me, O God'));
    expect(await verse(19, 50, '1'), startsWith('For the end, a Psalm of David'));
    expect(await verse(19, 151, '1'), isNotNull);
    final chapters = await repo.bibleChapters(19, translation: t);
    expect(chapters[49].name, 'Psalm 50');
  });

  test('the arranged seams land on the Synodal passage', () async {
    expect(await verse(29, 2, '28'), contains('pour out of my Spirit'));
    expect(await verse(29, 3, '1'), contains('captivity of Juda'));
    expect(await verse(39, 4, '4'), startsWith('Remember the law of my servant Moses'));
    expect(await verse(39, 4, '5'), contains('Elias the Thesbite'));
    expect(await verse(16, 1, '1'), startsWith('The words of Neemias'));
    expect(await verse(20, 24, '23'), contains('to you that are wise'));
    expect(await verse(20, 24, '22a'), isNotNull, reason: 'LXX-only sayings stay in 24');
    expect(await verse(20, 24, '22f'), isNull, reason: 'moved to 30:1');
    expect(await verse(20, 30, '1'), startsWith('<i>My</i> son, reverence my words'));
    expect(await verse(20, 30, '15'), contains('horse-leech'));
    expect(await verse(20, 30, '33'), startsWith('Milk out milk'));
    expect(await verse(20, 31, '1'), contains('My words have been spoken by God'));
    expect(await verse(20, 31, '10'), startsWith('Who shall find a virtuous woman'));
    expect(await verse(27, 13, '1'), contains('Joacim'));
    expect(await verse(27, 14, '1'), contains('Astyages'));
    expect(await verse(17, 1, '1b'), isNotNull, reason: 'Esther additions keep their lettered verses');
    expect(await verse(50, 1, '1'), contains('second book of the prophet Esdras'));
    expect(await verse(54, 3, '16'), startsWith('For God so loved the world'));
  });

  test('clean markup: italics balanced, no USFM left over', () async {
    final db = AppDatabase.instance.db;
    final rows = await db.query('bible_book_bk', columns: ['chapter_text']);
    final all = rows.map((r) => r['chapter_text'] as String).join();
    expect('<i>'.allMatches(all).length, '</i>'.allMatches(all).length);
    expect(all.contains('\\'), isFalse);
    expect(RegExp(r'<i> | </i>').hasMatch(all), isFalse);
    expect(all.contains('strong='), isFalse);
  });

  test('every calendar reading that resolves in the Synodal resolves here too',
      () async {
    final reader = GospelReading(repo);
    final missing = <String>[];
    for (final name in readingNames) {
      final syn = await reader.resolve(name, translation: 'synodal');
      if (syn.body.trim().isEmpty) continue;
      final en = await reader.resolve(name, translation: t);
      if (en.body.trim().isEmpty) missing.add(name);
    }
    expect(readingNames.length, greaterThan(800));
    expect(missing, isEmpty, reason: missing.join('\n'));
  });

  test('every calendar reading shows the same verses as the Synodal', () async {
    // Verse labels ("9.6") of a resolved reading, in order.
    // (Some Synodal chapters put a plain space after the number, not U+00A0.)
    List<String> labels(String body) =>
        RegExp(r'(?:^|<br>|\n)(\d+)\.(\d+[a-z]?)[  ]')
            .allMatches(body)
            .map((m) => '${m[1]}.${m[2]}')
            .toList();
    final reader = GospelReading(repo);
    final diffs = <String, String>{};
    for (final name in readingNames) {
      final syn = labels((await reader.resolve(name, translation: 'synodal')).body);
      if (syn.isEmpty) continue;
      final en = labels((await reader.resolve(name, translation: t)).body);
      if (syn.join(',') != en.join(',')) {
        final onlySyn = syn.where((l) => !en.contains(l)).join(' ');
        final onlyEn = en.where((l) => !syn.contains(l)).join(' ');
        diffs[name] = '$onlySyn | $onlyEn';
      }
    }
    // The genuine differences, each pinned (Synodal-only | Brenton/KJV-only):
    // the Septuagint's own plusses and minuses in Proverbs, and three verse
    // splits (Wisdom 5:23/24, 2 Cor 11:32/33, 3 John 14/15). Anything else —
    // a seam drifting, a missing verse — fails here.
    const expected = {
      '2 Кор.,XI:21-XII:9': ' | 11.33',
      '2 Кор.,XI:31-XII:9': ' | 11.33',
      '3 Ин.,I:1-15': '1.15 | ',
      'Прем. Солом.,V:15-VI:3': '5.24 | ',
      'Притч.,I:1-20': '1.16 | ',
      'Притч.,III:1-18': ' | 3.16a',
      'Притч.,III:19-34': ' | 3.22a',
      'Притч.,III:34-IV:22': '4.7 | ',
      'Притч.,IX:1-11': ' | 9.10a',
      'Притч.,IX:12-18': ' | 9.12a 9.12b 9.12c 9.18a 9.18b 9.18c 9.18d',
      'Притч.,VI:20-VII:1': ' | 7.1a',
      'Притч.,VI:3-20': ' | 6.8a 6.8b 6.8c 6.11a',
      'Притч.,VIII:1-21': ' | 8.21a',
      'Притч.,VIII:32-IX:11': '8.33 | 9.10a',
      'Притч.,X:1-22': ' | 10.4a',
      'Притч.,X:31-XI:12': '11.4 | ',
      'Притч.,XII:23-XIII:9': '13.6 | 13.9a',
      'Притч.,XII:8-22': ' | 12.11a 12.13a',
      'Притч.,XIII:20-XIV:6': '13.26 | ',
      'Притч.,XV:20-XVI:9': '15.31 16.1 16.3 16.4 16.6 | 15.27a 15.28a 15.29a 15.29b',
      'Притч.,XV:7-19': ' | 15.18a',
      'Притч.,XVI:17-XVII:17': ' | 17.6a 17.16a',
      'Притч.,XXI:3-21': '21.5 | ',
      'Притч.,XXIII:15-XXIV:5': '23.23 | ',
    };
    expect(diffs, expected);
  });

  test('anchors: Isaiah 9 and 64, Nehemiah 4, Romans 14, Daniel 3, 3 Kingdoms, no subscriptions',
      () async {
    expect(await verse(23, 9, '6'), startsWith('For a child is born'));
    expect(await verse(23, 9, '1'), isNotNull);
    expect(await verse(23, 64, '1'), startsWith('If thou wouldest open the heaven'));
    expect(await verse(23, 64, '2'), startsWith('as wax melts'));
    expect(await verse(16, 4, '6'), isNull, reason: 'no LXX verse');
    expect(await verse(16, 4, '7'), contains('Sanaballat and Tobia'));
    expect(await verse(16, 4, '1'), contains('Sanaballat heard that we were building'));
    expect(await verse(63, 14, '24'), isNotNull);
    expect(await verse(63, 16, '25'), isNull);
    expect(await verse(63, 16, '24'), isNot(contains('Written to')));
    expect(await verse(27, 3, '98'), isNotNull, reason: 'Synodal 3:98-100');
    expect(await verse(11, 21, '1'), contains('Nabuthai'));
    expect(await verse(44, 1, '1'), contains('All wisdom'));
    expect(await verse(20, 30, '1'), isNot(contains(']')));
    final db = AppDatabase.instance.db;
    final rows = await db.query('bible_book_bk', columns: ['chapter_text']);
    expect(rows.any((r) => (r['chapter_text'] as String).contains('Written to the')),
        isFalse);
  });

  test('no chapter break is left a plain shift from the Synodal', () async {
    // A boundary N/N+1 "looks like" a shift when the Synodal has d more verses
    // in N and d fewer in N+1. After the import, the only ones left are those
    // checked by content to be aligned already (the importer's NOT_A_SHIFT).
    final db = AppDatabase.instance.db;
    Future<Map<int, int>> maxes(String table, int book) async => {
          for (final r in await db.query(table,
              columns: ['chapter_id', 'chapter_text'],
              where: 'id_bible = ?', whereArgs: [book]))
            r['chapter_id'] as int: RegExp(r'<p>(\d+)')
                .allMatches(r['chapter_text'] as String? ?? '')
                .map((m) => int.parse(m[1]!))
                .fold(0, (a, b) => a > b ? a : b),
        };
    final left = <String>[];
    for (var b = 1; b <= 77; b++) {
      final s = await maxes('bible_book', b);
      final k = await maxes('bible_book_bk', b);
      for (final n in s.keys) {
        if (!s.containsKey(n + 1) || !k.containsKey(n) || !k.containsKey(n + 1)) {
          continue;
        }
        final d = s[n]! - k[n]!, d2 = k[n + 1]! - s[n + 1]!;
        if (d == d2 && d != 0) left.add('$b:$n');
      }
    }
    expect(left.toSet(), {'23:2', '41:6', '44:16'});
  });

  test('the info panel cites both sources and discloses the arrangement', () {
    final src = bibleSource(t);
    expect(src.name, contains('Brenton'));
    expect(src.name, contains('King James'));
    expect(src.name, contains('1844'));
    expect(src.license, 'Public domain');
    expect(src.url, contains('ebible.org'));
    for (final word in ['Susanna', 'Nehemiah', '2 Esdras', 'United Kingdom',
        'italics', 'Square brackets', 'Isaiah 8–9', 'Romans 14:24–26',
        'Jeremiah 25–51', 'Sirach 30–36']) {
      expect(src.note, contains(word));
    }
    expect(src.note,
        contains('Joel 2:28–32 is the Septuagint\'s Joel 3:1–5, and Joel 3 its Joel 4.'));
    expect(src.note, contains('Tobit, Judith, the Wisdom of Solomon, Sirach, Baruch, '
        '1 and 2 Maccabees, 1 Esdras, Susanna and Bel — are printed there in the '
        'King James Version\'s text'));
  });
}
