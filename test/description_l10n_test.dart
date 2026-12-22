// Translated saints' lives (description_holiday_l10n, keyed by (_id, lang)).
//
// The Russian text stays in description_holiday; a translation is a row per
// language. The reader asks for (id, lang) and falls back to the Russian row
// per entry, so a partly translated language never shows a blank. See
// docs/translation/README.md.
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/content_source.dart';
import 'package:orthodox_way/data/database.dart';
import 'package:orthodox_way/data/repository.dart';
import 'package:orthodox_way/l10n/app_localizations.dart';
import 'package:orthodox_way/l10n/labels.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:sqflite/sqflite.dart';

import 'support/test_database.dart';

final _cyrillic = RegExp(r'[\u0400-\u04FF]');

void main() {
  final repo = Repository.instance;
  late Database db;

  setUpAll(() async {
    await TestDatabase.open();
    db = AppDatabase.instance.db;
  });

  Future<int> anyTranslatedId(String lang) async {
    final rows = await db.query('description_holiday_l10n',
        columns: ['_id'], where: 'lang = ?', whereArgs: [lang], limit: 1);
    expect(rows, isNotEmpty, reason: 'the bundled DB carries $lang lives');
    return rows.first['_id'] as int;
  }

  test('an English life opens in English, with its provenance', () async {
    final id = await anyTranslatedId('en');
    final row = (await repo.holidayDescription(id, lang: 'en'))!;
    expect(row.raw['lang'], 'en');
    expect(row.name, isNot(matches(_cyrillic)));
    expect(row.text, isNot(matches(_cyrillic)));
    expect(row.text, startsWith('<b>${row.name}</b>'));
    expect(row.raw['name_title'], isNot(matches(_cyrillic)));
    final src = descriptionSource(row.raw);
    expect(src.name, contains('English translation'));
    expect(src.url, startsWith('http'));
    expect(src.note, isNotEmpty);
  });

  test('the Russian original is unchanged and still the default', () async {
    final id = await anyTranslatedId('en');
    final ru = (await repo.holidayDescription(id))!;
    final raw = await db.query('description_holiday',
        where: '_id = ?', whereArgs: [id]);
    expect(ru.raw['lang'], 'ru');
    expect(ru.name, raw.first['name']);
    expect(ru.text, raw.first['holiday_description']);
    final src = descriptionSource(ru.raw);
    expect(src.license, contains(upstreamSource.license));
    expect(src.name, isNot(contains('/')), reason: 'the site, not a URL');
    expect(src.url, startsWith('http'));
  });

  test('an entry with no row in the language falls back to Russian, never blank',
      () async {
    // Every entry has English now; a language with no translations shows the
    // same fallback a partly translated one does.
    final id = await anyTranslatedId('en');
    final row = (await repo.holidayDescription(id, lang: 'de'))!;
    expect(row.raw['lang'], 'ru');
    expect(row.text, isNotEmpty);
  });

  test('the language switch lists Russian first, then the translations',
      () async {
    final id = await anyTranslatedId('en');
    expect(await repo.holidayDescriptionLanguages(id), ['ru', 'en']);
  });

  test('every translation keeps the Russian paragraph and line structure', () async {
    // One paragraph for one paragraph (docs/translation/README.md, rule 2), so
    // the two can be read side by side.
    final rows = await db.rawQuery(
        'SELECT t._id, t.holiday_description AS tr, d.holiday_description AS ru '
        'FROM description_holiday_l10n t JOIN description_holiday d ON d._id = t._id');
    int paras(String s) => s
        .replaceAll('\r\n', '\n')
        .trim()
        .split(RegExp(r'\n[ \t\u00a0]*\n+'))
        .where((p) => p.trim().isNotEmpty)
        .length;
    int lines(String s) =>
        s.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).length;
    for (final r in rows) {
      expect(paras(r['tr'] as String), paras(r['ru'] as String),
          reason: 'entry ${r['_id']}: paragraphs');
      expect(lines(r['tr'] as String), lines(r['ru'] as String),
          reason: 'entry ${r['_id']}: lines');
    }
  });

  test('every content language gets a real name in the switch', () async {
    // A language with lives but no interface yet must not read "System default".
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final langs = (await db.rawQuery(
            'SELECT DISTINCT lang FROM description_holiday_l10n'))
        .map((r) => r['lang'] as String)
        .followedBy(['ru', 'de', 'uk', 'xx']);
    for (final code in langs) {
      final label = contentLanguageLabel(l10n, code);
      expect(label, isNot(l10n.languageSystemDefault), reason: code);
      expect(label, isNotEmpty, reason: code);
    }
    expect(contentLanguageLabel(l10n, 'xx'), 'XX');
  });

  test('a corrected entry shows its correction note in each language', () async {
    // content_corrections: validated fixes of plain mistakes in the Russian
    // source (docs/translation/README.md §5a), with a note per language.
    final rows = await db.query('content_corrections',
        where: "tbl = 'description_holiday'", limit: 50);
    expect(rows, isNotEmpty);
    for (final r in rows) {
      final id = r['_id'] as int;
      final lang = r['lang'] as String;
      final row = (await repo.holidayDescription(id, lang: lang))!;
      if (row.raw['lang'] != lang) continue; // not translated into it
      expect(descriptionSource(row.raw).note, contains(r['note'] as String),
          reason: 'entry $id ($lang)');
      if (lang != 'ru') {
        expect(r['note'] as String, isNot(matches(_cyrillic)), reason: 'entry $id');
      }
    }
  });

  test('every translated or replaced text says whether we translated it', () async {
    // ai_translation: 'y' for a text produced by our translation, 'n' for one
    // published as is (docs/translation/README.md §2). The reader may be told.
    final l10n = await db.rawQuery(
        'SELECT ai_translation AS a, COUNT(*) AS n FROM description_holiday_l10n GROUP BY a');
    expect(l10n.map((r) => r['a']).toSet().difference({'y', 'n'}), isEmpty);
    expect(l10n.firstWhere((r) => r['a'] == 'y')['n'] as int, greaterThan(3000));
    final src = await db.rawQuery('SELECT ai_translation AS a FROM content_sources');
    expect(src.map((r) => r['a']).toSet().difference({'y', 'n'}), isEmpty);
    final id = await anyTranslatedId('en');
    final en = (await repo.holidayDescription(id, lang: 'en'))!;
    expect(en.raw['ai_translation'], isIn(['y', 'n']));
  });

  test('a replaced Russian text is credited to its own source', () async {
    // content_sources: an entry that carries its text from another source is
    // credited with that source's terms
    // (content/replacements, docs/translation/README.md §5b).
    final rows = await db.query('content_sources',
        where: "tbl = 'description_holiday' AND lang = 'ru'");
    expect(rows, isNotEmpty);
    for (final r in rows) {
      final id = r['_id'] as int;
      final ru = descriptionSource((await repo.holidayDescription(id))!.raw);
      expect(ru.name, r['src_name'], reason: 'entry $id');
      expect(ru.url, r['src_url'], reason: 'entry $id');
      expect(ru.license, r['src_license'], reason: 'entry $id');
      expect(ru.note, contains(r['src_note'] as String), reason: 'entry $id');
      final en = (await repo.holidayDescription(id, lang: 'en'))!;
      if (en.raw['lang'] == 'en') {
        final s = descriptionSource(en.raw);
        // The English may link its own page of the same source (e.g. its English version).
        expect(Uri.parse(s.url).host, Uri.parse(r['src_url'] as String).host,
            reason: 'entry $id');
        expect(s.license, isNot(contains('Apache')), reason: 'entry $id');
      }
    }
    // Every other Russian row keeps the upstream credit.
    final other = (await db.rawQuery(
            "SELECT _id FROM description_holiday WHERE _id NOT IN "
            "(SELECT _id FROM content_sources) LIMIT 1"))
        .first['_id'] as int;
    expect(descriptionSource((await repo.holidayDescription(other))!.raw).license,
        contains('Apache'));
  });

  group('Menologion in English', () {
    test('lists every entry, the English names first', () async {
      // Exactly the call the Menologion screen makes (no limit argument).
      final all = await repo.allSaints(lang: 'en');
      final count = (await db.rawQuery(
              'SELECT COUNT(*) AS n FROM description_holiday'))
          .first['n'] as int;
      expect(all, hasLength(count), reason: 'nothing is hidden');
      final translated = (await db.rawQuery(
              "SELECT COUNT(*) AS n FROM description_holiday_l10n WHERE lang = 'en'"))
          .first['n'] as int;
      expect(all.take(translated).every((r) => !_cyrillic.hasMatch(r.name)), isTrue);
      final id = await anyTranslatedId('en');
      final en = (await repo.holidayDescription(id, lang: 'en'))!;
      expect(all.firstWhere((r) => r.id == id).name, en.name);
    });

    test('finds an entry by its English name and by its Russian one', () async {
      final id = await anyTranslatedId('en');
      final en = (await repo.holidayDescription(id, lang: 'en'))!;
      final ru = (await repo.holidayDescription(id))!;
      final word = en.name.split(' ').last;
      expect((await repo.saintsSearch(word, lang: 'en', limit: 100000))
          .map((r) => r.id), contains(id));
      expect((await repo.saintsSearch(ru.name, lang: 'en', limit: 100000))
          .map((r) => r.id), contains(id));
    });

    test('the Russian list is every entry, by name, as before', () async {
      final rows = await db.query('description_holiday',
          columns: ['_id', 'name'], orderBy: 'name, _id');
      final got = await repo.allSaints();
      expect(got.map((r) => r.id), rows.map((r) => r['_id']));
      expect(got.map((r) => r.name), rows.map((r) => r['name']));
    });
  });
}
