// Case-insensitive search across the app.
//
// SQLite's `LIKE` — and its `lower()` — fold only ASCII, so no Cyrillic query
// ever matched a differently-cased name: `%ксения%` found one row where
// `%Ксения%` found three. Finding a saint depended on capitalising the way the
// data happens to.
//
// The fix builds a `GLOB` pattern spelling each letter as a class (`[Кк]`), which
// SQLite matches UTF-8-aware and, unlike folding in Dart, still runs inside the
// query — which matters for the Bible search, whose column is the entire text.
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/repository.dart';

import 'support/test_database.dart';

void main() {
  final repo = Repository.instance;

  setUpAll(() async => TestDatabase.open());

  group('caseInsensitiveGlob', () {
    test('spells each cased letter as a class', () {
      expect(Repository.caseInsensitiveGlob('Ксения'),
          '*[Кк][Сс][Ее][Нн][Ии][Яя]*');
    });

    test('every casing of a word yields the same pattern', () {
      final patterns = ['Ксения', 'ксения', 'КСЕНИЯ', 'кСеНиЯ']
          .map(Repository.caseInsensitiveGlob)
          .toSet();
      expect(patterns, hasLength(1));
    });

    test('is null for a blank query, so callers can tell it apart', () {
      // "match everything" and "match nothing" are different answers.
      expect(Repository.caseInsensitiveGlob(''), isNull);
      expect(Repository.caseInsensitiveGlob('   '), isNull);
    });

    test('neutralises GLOB metacharacters instead of obeying them', () {
      // Without this, a `*` typed by the user would match anything. Note the
      // cased ASCII letters get classes too, which is the same rule as Cyrillic.
      expect(Repository.caseInsensitiveGlob('a*b'), '*[Aa][*][Bb]*');
      expect(Repository.caseInsensitiveGlob('a?b'), '*[Aa][?][Bb]*');
      expect(Repository.caseInsensitiveGlob('a[b]'), '*[Aa][[][Bb][]]*');
    });

    test('leaves uncased characters alone', () {
      expect(Repository.caseInsensitiveGlob('1-2'), '*1-2*');
    });
  });

  group('Месяцеслов', () {
    test('finds Ксения whatever the casing — the reported bug', () async {
      final expected = (await repo.saintsSearch('Ксения')).map((r) => r.name);
      expect(expected, isNotEmpty);

      for (final query in ['ксения', 'КСЕНИЯ', 'кСеНиЯ', '  Ксения  ']) {
        final got = await repo.saintsSearch(query);
        expect(got.map((r) => r.name), expected,
            reason: 'query "$query" must return the same saints');
      }
    });

    test('finds the saints the original app lists for Ксения', () async {
      final names = (await repo.saintsSearch('ксения')).map((r) => r.name);
      expect(
          names,
          containsAll(<String>[
            'Блаженная Ксения Петербургская, Христа ради юродивая',
            'Преподобная Ксения (в миру Евсевия) Миласская, диакониса',
            'Преподобномученица Ксения Петрухина, послушница',
          ]));
    });

    test('an empty query lists saints rather than nothing', () async {
      expect(await repo.saintsSearch(''), isNotEmpty);
    });

    test('a query that matches nothing returns nothing', () async {
      expect(await repo.saintsSearch('щщщщщ'), isEmpty);
    });

    test('honours its limit', () async {
      // 'и' appears in almost every name, so this would otherwise be thousands.
      expect((await repo.saintsSearch('и', limit: 5)), hasLength(5));
    });
  });

  group('Молитвослов', () {
    test('finds a prayer whatever the casing', () async {
      final expected =
          (await repo.prayersSearch('ru', 'Иоанну')).map((r) => r.name).toList();
      expect(expected, isNotEmpty);
      final lower = (await repo.prayersSearch('ru', 'иоанну')).map((r) => r.name);
      expect(lower, expected);
    });

    test('spans both prayers and akathists', () async {
      final rows = await repo.prayersSearch('ru', 'Иоанну');
      expect(rows.map((r) => r.raw['kind']).toSet(), containsAll(['pr', 'ak']),
          reason: 'search must not be limited to one tab');
    });

    test('every hit carries what the caller needs to open it', () async {
      for (final row in await repo.prayersSearch('ru', 'Акафист')) {
        expect(row.raw['kind'], anyOf('pr', 'ak'));
        expect(row.uid, isNotNull, reason: 'a hit must carry its uid');
        final full =
            await repo.prayerByUid('ru', row.raw['kind'] as String, row.uid!);
        expect(full, isNotNull, reason: 'hit "${row.name}" does not resolve');
        expect(full!.text, isNotNull);
      }
    });

    test('a blank query returns nothing rather than the whole book', () async {
      expect(await repo.prayersSearch('ru', ''), isEmpty);
      expect(await repo.prayersSearch('ru', '  '), isEmpty);
    });

    test('works for Church Slavonic too, in its own orthography', () async {
      // The cs tables are stored in Unicode Church Slavonic ("Мл҃твы
      // ᲂу҆́трєннїѧ", "А҆ка́ѳїстъ …"), so a modern-Russian query genuinely matches
      // nothing there — that is the data, not a search fault.
      expect(await repo.prayersSearch('cs', 'молитвы'), isEmpty);

      // A distinctive Church Slavonic digraph — ѳ (fita) + і — folded both ways.
      final lower = await repo.prayersSearch('cs', 'ѳї');
      expect(lower, isNotEmpty);
      final upper = await repo.prayersSearch('cs', 'ѲЇ');
      expect(lower.map((r) => r.name), upper.map((r) => r.name),
          reason: 'case folding must work for Church Slavonic letters too');
    });
  });

  group('other searches got the same fix', () {
    test('the dictionary is case-insensitive', () async {
      final upper = await repo.dictionarySearch('Пост');
      final lower = await repo.dictionarySearch('пост');
      expect(upper, isNotEmpty);
      expect(lower.map((r) => r.name), upper.map((r) => r.name));
    });

    test('the Bible search is case-insensitive', () async {
      // Runs inside SQLite over the full text; folding in Dart would have meant
      // loading the whole Bible into memory.
      final upper = await repo.bibleSearch('Воскресе');
      final lower = await repo.bibleSearch('воскресе');
      expect(upper, isNotEmpty);
      expect(lower.map((r) => r.name), upper.map((r) => r.name));
    });
  });
}
