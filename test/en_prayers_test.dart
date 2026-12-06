// The prayer data model (db v107): prayers keyed by a universal UUID (`uid`)
// generated on the Russian etalon and reused across languages, with universal
// `section_uid`s whose names are localized per language in `prayer_sections`.
//
// English is a PARTIAL set (public-domain Hapgood): it shows ONLY the prayers we
// have — no cross-language fallback in the list — but each shares its uid with
// the Russian (and Church Slavonic) version of the same prayer, so they map.
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/models.dart';
import 'package:orthodox_way/data/repository.dart';

import 'support/test_database.dart';

bool _hasCyrillic(String s) => RegExp('[Ѐ-ӿ]').hasMatch(s);

void main() {
  final repo = Repository.instance;
  setUpAll(() async => TestDatabase.open());

  // Every 'pr' prayer for a language, keyed by uid, walking groups -> prayers.
  Future<Map<String, NamedRow>> allPr(String lang) async {
    final out = <String, NamedRow>{};
    for (final g in await repo.prayerGroups(lang, 'pr')) {
      for (final p in await repo.prayersInGroup(lang, 'pr', g.uid!)) {
        out[p.uid!] = p;
      }
    }
    return out;
  }

  Future<String> uidBySearch(String lang, String kind, String query) async {
    final hits = await repo.prayerSearch(lang, kind, query);
    expect(hits, isNotEmpty, reason: '$lang $kind "$query"');
    return hits.first.uid!;
  }

  group('universal uid maps a prayer across languages', () {
    test('the Creed shares one uid in Russian, Church Slavonic and English',
        () async {
      final ru = await uidBySearch('ru', 'pr', 'Символ веры');
      final en = await uidBySearch('en', 'pr', 'Symbol of Faith');
      expect(en, ru, reason: 'EN Creed must carry the RU etalon uid');
      // CS Creed has a different name; find it by the shared uid instead.
      expect((await allPr('cs')).keys, contains(ru),
          reason: 'CS Creed must carry the RU etalon uid');
    });

    test('sections are universal — same section_uid, localized name', () async {
      final ru = await repo.prayerGroups('ru', 'pr');
      final en = await repo.prayerGroups('en', 'pr');
      final ruVarious = ru.firstWhere((g) => g.name == 'Молитвы разные');
      final enVarious = en.firstWhere((g) => g.name == 'Various Prayers');
      expect(enVarious.uid, ruVarious.uid,
          reason: 'the same section, named per language');
    });
  });

  group('English is a partial, only-available set', () {
    test('shows only the sections that contain an English prayer', () async {
      final en = await repo.prayerGroups('en', 'pr');
      final ru = await repo.prayerGroups('ru', 'pr');
      expect(en.length, lessThan(ru.length));
      expect(
          en.map((g) => g.name),
          containsAll([
            'Prayer Rules',
            'Common Troparia and Kontakia',
            'Liturgical Services',
            'Various Prayers',
            'Selected Psalms',
          ]));
      for (final g in en) {
        expect(_hasCyrillic(g.name), isFalse, reason: g.name);
      }
    });

    test('shows only the prayers we have — no Russian fallback', () async {
      final en = await allPr('en');
      // 42 + Selected Psalms 26 and 90 (added from the WEB alongside Psalm 50).
      expect(en.length, 44);
      for (final row in en.values) {
        expect(_hasCyrillic(row.text ?? ''), isFalse, reason: row.name);
        expect(row.raw['is_en'], isTrue);
      }
    });

    test('the akathists tab is empty in English', () async {
      expect(await repo.prayerGroups('en', 'ak'), isEmpty);
    });
  });

  group('an English prayer', () {
    test('renders English text with source metadata', () async {
      final uid = await uidBySearch('en', 'pr', 'Symbol of Faith');
      final creed = await repo.prayerByUid('en', 'pr', uid);
      expect(creed!.name, 'The Symbol of Faith');
      expect(creed.text, contains('I believe in one God'));
      expect(_hasCyrillic(creed.text!), isFalse);
      expect(creed.raw['src_license'], contains('Public domain'));
      expect(creed.raw['src_url'], startsWith('http'));
    });

    test('is the Orthodox Creed — no filioque', () async {
      final uid = await uidBySearch('en', 'pr', 'Symbol of Faith');
      final creed = (await repo.prayerByUid('en', 'pr', uid))!.text!;
      expect(creed,
          contains('proceedeth from the Father, Who with the Father and the Son'));
      expect(creed, isNot(contains('proceedeth from the Father and the Son')));
    });

    test('keeps the liturgical rubric markup (St Ephraim)', () async {
      final uid = await uidBySearch('en', 'pr', 'Ephraim');
      final ephraim = (await repo.prayerByUid('en', 'pr', uid))!;
      expect(ephraim.text, contains('O Lord and Master of my life'));
      expect(ephraim.text, contains('#aa2c2c'));
    });
  });

  group('the English morning & evening rules (Orloff)', () {
    test('the morning rule shares the etalon uid and sits in Prayer Rules',
        () async {
      final ru = await uidBySearch('ru', 'pr', 'Молитвы утренние');
      final en = await uidBySearch('en', 'pr', 'Morning Prayers');
      expect(en, ru, reason: 'EN morning rule carries the RU etalon uid');
      final groups = await repo.prayerGroups('en', 'pr');
      final rules = groups.firstWhere((g) => g.name == 'Prayer Rules');
      final uids = (await repo.prayersInGroup('en', 'pr', rules.uid!))
          .map((p) => p.uid);
      expect(uids, contains(en));
    });

    test('the evening rule shares the etalon uid', () async {
      final ru = await uidBySearch('ru', 'pr', 'Молитвы на сон грядущим');
      final en = await uidBySearch('en', 'pr', 'Evening Prayers');
      expect(en, ru, reason: 'EN evening rule carries the RU etalon uid');
    });

    test('the morning rule is faithful English with Orloff provenance',
        () async {
      final uid = await uidBySearch('en', 'pr', 'Morning Prayers');
      final rule = (await repo.prayerByUid('en', 'pr', uid))!;
      expect(_hasCyrillic(rule.text!), isFalse);
      // The Fathers Orloff prints in the morning rule.
      expect(rule.text, contains('Macarius'));
      expect(rule.text, contains('Basil the Great'));
      expect(rule.text, contains('Guardian Angel'));
      expect(rule.text, contains('#aa2c2c')); // rubric markup preserved
      expect(rule.raw['src_name'], contains('Orloff'));
      expect(rule.raw['src_license'], contains('Public domain'));

      // v112: two prayers the Russian rule has but Orloff omitted from his
      // morning selection, supplied verbatim from his own Midnight Office and
      // placed in the Russian order (Creed after Ps 50; Basil VI after V).
      expect(rule.text, contains('The Symbol of Faith'));
      expect(rule.text, contains('I believe in one God the Father Almighty'));
      expect(rule.text, contains('Prayer VI, of the same saint'));
      expect(rule.text, contains('Thee we bless, O God on high'));
      final t = rule.text!;
      expect(t.indexOf('The Symbol of Faith'),
          greaterThan(t.indexOf('50th Psalm')));
      expect(t.indexOf('The Symbol of Faith'),
          lessThan(t.indexOf('Prayer I, of the holy Macarius')));
      expect(t.indexOf('Prayer VI, of the same saint'),
          greaterThan(t.indexOf('Prayer V, of the holy Basil')));
      expect(t.indexOf('Prayer VI, of the same saint'),
          lessThan(t.indexOf('Prayer to the Guardian Angel')));
      expect(rule.raw['src_note'], contains('Midnight Office'));
    });

    test('the evening rule includes Chrysostom and Antioch', () async {
      final uid = await uidBySearch('en', 'pr', 'Evening Prayers');
      final rule = (await repo.prayerByUid('en', 'pr', uid))!;
      expect(rule.text, contains('Goldenmouthed')); // St John Chrysostom
      expect(rule.text, contains('Antioch'));
      expect(rule.raw['src_name'], contains('Orloff'));
    });

    test('imperial commemorations are neutralized, not machine-changed',
        () async {
      for (final name in const ['Morning Prayers', 'Evening Prayers']) {
        final uid = await uidBySearch('en', 'pr', name);
        final text = (await repo.prayerByUid('en', 'pr', uid))!.text!;
        expect(text, isNot(contains('Emperor')), reason: name);
        expect(text, isNot(contains('Nicholas')), reason: name);
        expect(text, isNot(contains('Tsar')), reason: name);
      }
      final morning = (await repo.prayerByUid(
              'en', 'pr', await uidBySearch('en', 'pr', 'Morning Prayers')))!
          .text!;
      expect(morning, contains('our country, its authorities and armed forces'));
    });
  });

  group('the English liturgical services (Orloff)', () {
    test('the First Hour shares the etalon uid and sits in Liturgical Services',
        () async {
      final ru = await uidBySearch('ru', 'pr', 'Час первый');
      final en = await uidBySearch('en', 'pr', 'The First Hour');
      expect(en, ru, reason: 'EN First Hour carries the RU etalon uid');
      final services = (await repo.prayerGroups('en', 'pr'))
          .firstWhere((g) => g.name == 'Liturgical Services');
      final uids = (await repo.prayersInGroup('en', 'pr', services.uid!))
          .map((p) => p.uid);
      expect(uids, contains(en));
    });

    test('all six services are present, in English, from Orloff', () async {
      const names = [
        'The Six Psalms',
        'The First Hour',
        'The Third Hour',
        'The Sixth Hour',
        'The Ninth Hour',
        'The Typika',
      ];
      for (final name in names) {
        final row = await repo.prayerByUid(
            'en', 'pr', await uidBySearch('en', 'pr', name));
        expect(row, isNotNull, reason: name);
        expect(_hasCyrillic(row!.text!), isFalse, reason: name);
        expect(row.raw['src_name'], contains('Orloff'), reason: name);
      }
    });

    test('the Six Psalms carry real psalm text, not a stub', () async {
      final six = (await repo.prayerByUid(
              'en', 'pr', await uidBySearch('en', 'pr', 'The Six Psalms')))!
          .text!;
      expect(six, contains('Psalm iii.'));
      expect(six, contains('O Lord, why are they multiplied that afflict me'));
      expect(six, contains('#aa2c2c')); // rubric markup preserved
    });

    test('the Typika Kontakion of the Cross is neutralized', () async {
      final typika = (await repo.prayerByUid(
              'en', 'pr', await uidBySearch('en', 'pr', 'The Typika')))!
          .text!;
      expect(typika, isNot(contains('Emperor')));
      expect(typika, isNot(contains('Tsar')));
    });
  });

  group('the English daily-office ordinaries (Orloff)', () {
    const ordinaries = {
      'Matins': 'Утреня',
      'Vespers': 'Вечерня',
      'Great Compline': 'Великое повечерие',
      'The Daily Midnight Office': 'Полунощница вседневная',
    };

    test('all four map to the etalon uid and sit in Liturgical Services',
        () async {
      final services = (await repo.prayerGroups('en', 'pr'))
          .firstWhere((g) => g.name == 'Liturgical Services');
      final inSection = (await repo.prayersInGroup('en', 'pr', services.uid!))
          .map((p) => p.uid)
          .toSet();
      for (final e in ordinaries.entries) {
        final ru = await uidBySearch('ru', 'pr', e.value);
        final en = await uidBySearch('en', 'pr', e.key);
        expect(en, ru, reason: '${e.key} must carry the RU etalon uid');
        expect(inSection, contains(en), reason: e.key);
      }
    });

    test('no imperial commemoration survives in any ordinary', () async {
      for (final name in ordinaries.keys) {
        final text = (await repo.prayerByUid(
                'en', 'pr', await uidBySearch('en', 'pr', name)))!
            .text!;
        for (final term in const [
          'Emperor',
          'Autocrat',
          'Tsar',
          'Feodorovna',
          'Reigning House',
        ]) {
          expect(text, isNot(contains(term)), reason: '$name / $term');
        }
      }
    });
  });

  group('the English common troparia & kontakia (Octoechos + General Menaion)',
      () {
    test('the section holds all 25 commons, none Cyrillic, none edited',
        () async {
      final commons = (await repo.prayerGroups('en', 'pr'))
          .firstWhere((g) => g.name == 'Common Troparia and Kontakia');
      final rows = await repo.prayersInGroup('en', 'pr', commons.uid!);
      expect(rows.length, 25);
      for (final r in rows) {
        expect(_hasCyrillic(r.text ?? ''), isFalse, reason: r.name);
        // These are reproduced verbatim (no imperial content) — no note.
        expect(r.raw['src_note'], isNull, reason: r.name);
      }
    });

    test('the eight resurrectional tones map to the etalon and are complete',
        () async {
      final ru = await uidBySearch('ru', 'pr', 'Тропари и кондаки воскресные');
      final en = await uidBySearch('en', 'pr', 'Resurrectional Troparia');
      expect(en, ru, reason: 'the tones carry the RU etalon uid');
      final row = (await repo.prayerByUid('en', 'pr', en))!;
      final text = row.text!;
      for (var tone = 1; tone <= 8; tone++) {
        expect(text, contains('Tone $tone'), reason: 'tone $tone');
      }
      expect(RegExp('Troparion').allMatches(text).length, 8);
      expect(RegExp('Kontakion').allMatches(text).length, 8);
      expect(row.raw['src_name'], contains('Octoechos')); // provenance
    });

    test('saint-category commons carry Menaion provenance', () async {
      for (final name in const [
        'A Martyr',
        'A Prophet',
        'The Unmercenaries',
        'A Fool for Christ',
      ]) {
        final row = await repo.prayerByUid(
            'en', 'pr', await uidBySearch('en', 'pr', name));
        expect(row, isNotNull, reason: name);
        expect(row!.text, contains('Troparion'), reason: name);
        expect(row.raw['src_name'], contains('General Menaion'), reason: name);
      }
    });
  });

  group('edited prayers declare their edit', () {
    test('a neutralized prayer carries an editorial note', () async {
      for (final name in const ['Matins', 'The Typika', 'Morning Prayers']) {
        final row = await repo.prayerByUid(
            'en', 'pr', await uidBySearch('en', 'pr', name));
        final note = row!.raw['src_note'];
        expect(note, isA<String>(), reason: '$name should carry a note');
        expect(note as String, contains('modern-neutral'), reason: name);
      }
    });

    test('a verbatim prayer carries no editorial note', () async {
      for (final name in const ['The First Hour', 'The Six Psalms']) {
        final row = await repo.prayerByUid(
            'en', 'pr', await uidBySearch('en', 'pr', name));
        expect(row!.raw['src_note'], isNull, reason: name);
      }
    });
  });

  test('prayerByUid falls back to Russian when the language lacks the prayer',
      () async {
    // The Optina Elders' prayer (20th c.) exists only in Russian.
    final uid = await uidBySearch('ru', 'pr', 'Оптинских старцев');
    final viaEn = await repo.prayerByUid('en', 'pr', uid);
    expect(viaEn, isNotNull, reason: 'link resolution falls back to Russian');
    expect(viaEn!.raw['lang'], 'ru');
    // But it is NOT listed in the English tree.
    expect((await allPr('en')).keys, isNot(contains(uid)));
  });

  test('Russian is the full tree, unaffected', () async {
    final ru = await allPr('ru');
    expect(ru.length, greaterThan(500));
    final uid = await uidBySearch('ru', 'pr', 'Символ веры');
    final creed = await repo.prayerByUid('ru', 'pr', uid);
    expect(creed!.text, contains('Ве́рую во еди́наго Бо́га'));
  });
}
