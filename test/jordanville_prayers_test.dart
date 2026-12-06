// The "EN - Jordanville" prayer set (prayers_jv_pr / prayers_jv_ak, db v129):
// English texts from St. Mary of Egypt Orthodox Church (ROCOR), Roswell,
// Georgia, used with permission, each on its Russian etalon uid.
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/content_source.dart';
import 'package:orthodox_way/data/database.dart';
import 'package:orthodox_way/data/repository.dart';
import 'package:orthodox_way/settings_controller.dart';

import 'support/test_database.dart';

const morning = 'd1b1deda-f6e3-5fed-ab92-1a8218305f47';
const evening = 'b2761cfa-5b7c-551d-853a-b3dfd5054798';
const preparation = 'd0ce94da-0e0b-5a38-ac9a-13e6d2c2b822';
const thanksgiving = '16e2423a-d167-5c29-9467-9bb660dc42f4';
const akJesus = '8f0797a1-9107-5411-ba2a-36de5a6af9da';
const akTheotokos = 'd66ce3f2-e96f-5f9e-b368-20959f67cba1';

void main() {
  final repo = Repository.instance;
  late List<Map<String, Object?>> pr, ak;

  setUpAll(() async {
    await TestDatabase.open();
    final db = AppDatabase.instance.db;
    pr = await db.query('prayers_jv_pr', orderBy: 'sort');
    ak = await db.query('prayers_jv_ak', orderBy: 'sort');
  });

  test('is an option of the prayers language', () {
    expect(SettingsController.prayersOptions, contains('jv'));
  });

  test('shows only its own sections, in canonical order', () async {
    final groups = await repo.prayerGroups('jv', 'pr');
    expect(groups.map((g) => g.name),
        ['Prayer Rules', 'Preparation for Holy Communion']);
    expect((await repo.prayerGroups('jv', 'ak')).map((g) => g.name),
        ['Various Akathists']);
  });

  test('the rules and the communion section hold the expected texts', () async {
    final groups = await repo.prayerGroups('jv', 'pr');
    final rules = await repo.prayersInGroup('jv', 'pr', groups[0].uid!);
    expect(rules.map((p) => p.uid), [morning, evening]);
    final communion = await repo.prayersInGroup('jv', 'pr', groups[1].uid!);
    expect(communion.length, 3);
    expect(communion[0].name, startsWith('Three Canons before Holy Communion'));
    expect(communion.skip(1).map((p) => p.uid), [preparation, thanksgiving]);
  });

  test('every text maps 1:1 onto its Russian etalon uid', () async {
    final db = AppDatabase.instance.db;
    for (final (kind, rows) in [('pr', pr), ('ak', ak)]) {
      for (final row in rows) {
        final uid = row['uid'] as String;
        final ru = await db.query('prayers_ru_$kind',
            where: 'uid = ?', whereArgs: [uid], limit: 1);
        if ((row['name_prayers'] as String).startsWith('Three Canons')) {
          // The parish's own trio (its first canon is the Supplicatory Canon
          // to our Sweetest Lord Jesus, not the Russian set's Canon of
          // Repentance), so it is a new prayer with a fresh uid.
          expect(ru, isEmpty);
          continue;
        }
        expect(ru, hasLength(1), reason: '${row['name_prayers']}');
        expect(row['section_uid'], ru.single['section_uid']);
        expect(row['sort'], ru.single['sort']);
      }
    }
    expect([for (final r in ak) r['uid']], [akJesus, akTheotokos]);
  });

  test('the reader offers Jordanville in the per-prayer language switch',
      () async {
    expect(await repo.prayerLanguages('pr', morning), contains('jv'));
    expect(await repo.prayerLanguages('ak', akJesus), containsAll(['ru', 'jv']));
    final row = await repo.prayerByUid('jv', 'pr', morning);
    expect(row!.raw['lang'], 'jv');
  });

  test('cites the parish website and the permission', () {
    for (final row in [...pr, ...ak]) {
      final src = prayerSource(row);
      expect(src.name, contains('St. Mary of Egypt Orthodox Church'));
      expect(src.url, startsWith('https://www.stmaryofegypt.org/files/library/'));
      expect(src.license, 'Used with permission');
      expect(src.licenseUrl, 'https://www.stmaryofegypt.org/library');
      expect(src.note, contains('used with permission'));
    }
  });

  test('clean text: no PDF furniture, no page references, typos mended', () {
    for (final row in [...pr, ...ak]) {
      final html = row['text_prayers'] as String;
      final plain = html.replaceAll(RegExp(r'<[^>]+>'), ' ');
      expect(RegExp(r'\{[ib]{1,2}:').hasMatch(html), isFalse);
      expect(RegExp(r'\bpage \d+|next page', caseSensitive: false).hasMatch(plain),
          isFalse,
          reason: '${row['name_prayers']}');
      expect(plain.contains('Page '), isFalse);
      expect(RegExp(r'\b(\w{2,})\s+\1\b').hasMatch(plain), isFalse);
    }
    final m = pr.first['text_prayers'] as String;
    expect(m, contains('O Lord, blot out our sins'));
    expect(m, isNot(contains('blot but')));
    expect(m, contains('for the salvation of those'));
  });

  // The red-bold headings of a text, in order.
  List<String> headings(String html) => RegExp(r'<b>([^<]*)</b>')
      .allMatches(html)
      .map((m) => m[1]!)
      .toList();
  // The paragraph right after a heading.
  String after(String html, String heading) {
    final paras = html.split('\n\n');
    final i = paras.indexWhere((p) => p.contains('<b>$heading</b>'));
    expect(i, isNonNegative, reason: heading);
    return paras[i + 1];
  }

  test('morning: the full heading inventory, each prayer with its own body', () {
    final m = pr.firstWhere((r) => r['uid'] == morning)['text_prayers'] as String;
    expect(headings(m), [
      'The Prayer of the Publican:', 'The Beginning Prayer:',
      'Troparia to the Holy Trinity:',
      'Prayer of Saint Basil the Great to the Most Holy Trinity:', 'PSALM 50',
      'The Symbol of the Orthodox Faith:', 'Prayer I, of St. Macarius the Great:',
      'Prayer II, of the same saint:', 'Prayer III, of the same saint:',
      'Prayer IV, of the same saint:', 'Prayer V, of St. Basil the Great:',
      'Prayer VI, likewise by St. Basil:', 'Prayer to the Most Holy Theotokos:',
      'Prayer to our Lord Jesus Christ:', 'Prayer IX, to the Holy Guardian Angel:',
      'Prayer X, to the Most Holy Theotokos:',
      'Prayerful Invocation of the Saint Whose Name we bear:',
      'Song to the Most Holy Theotokos:', 'Troparion to the Cross:',
      'Final Prayer:', 'And the dismissal:',
      'A Morning Prayer of the Optina Elders', 'For the Living:', 'The Church',
      'The Russian Land, this land, and its authorities',
      'The Clergy, and all the faithful', "One's Spiritual father or confessor.",
      'Parents, family and friends', 'Those in afflictions', 'Enemies',
      'Apostates and all heretics', 'For the Departed:',
      'Rulers, the Clergy and Monastics', 'Parents and friends',
      'All other departed Orthodox Christians',
    ]);
    expect(after(m, 'Prayer I, of St. Macarius the Great:'),
        startsWith('O God, cleanse me a sinner'));
    expect(after(m, 'Prayer of Saint Basil the Great to the Most Holy Trinity:'),
        startsWith('As I rise from sleep'));
    // the page-12 sentence is whole
    expect(m, contains('rightly believe in Thee; and having risen from the dead'));
  });

  test('evening: the full heading inventory, Prayer I not swallowed', () {
    final e = pr.firstWhere((r) => r['uid'] == evening)['text_prayers'] as String;
    expect(headings(e), [
      'Troparia – 6th Tone', 'Prayer I, of St. Macarius the Great',
      'Prayer II, of St. Antiochus', 'Prayer III, to the Holy Spirit',
      'Prayer IV, of St. Macarius the Great', 'Prayer V', 'Prayer VI',
      'Prayer VII, of St. John Chrysostom', 'Prayer VIII, to our Lord Jesus Christ',
      'Prayer IX, to the Most Holy Theotokos', 'Prayer X, to the Holy Guardian Angel',
      'Kontakion to the Theotokos', 'The dismissal:', 'But a layman sayeth:',
    ]);
    expect(after(e, 'Prayer I, of St. Macarius the Great'),
        startsWith('O Eternal God and King of all creation'));
    expect(after(e, 'Prayer IX, to the Most Holy Theotokos'),
        startsWith('O good Mother of the Good King'));
    for (final omitted in ['St Peter of the Studium', 'St John of Damascus',
        'Remit, pardon, forgive', 'Forgive them that hate and wrong us',
        'the daily confession', 'Into Thy hands']) {
      expect(pr.firstWhere((r) => r['uid'] == evening)['src_note'],
          contains(omitted));
    }
  });

  test('akathists: thirteen kontakia and twelve ikoi, salutations one per line',
      () {
    final kontakia = [for (var n = 1; n <= 13; n++) 'Kontakion $n'];
    for (final row in ak) {
      final h = headings(row['text_prayers'] as String);
      expect(h.where((x) => x.startsWith('Kontakion ')).toSet(), kontakia.toSet());
      expect(h.where((x) => x.startsWith('Ikos ')).toSet().length, 12);
    }
    final jesus = ak.firstWhere((r) => r['uid'] == akJesus)['text_prayers'] as String;
    final paras = jesus.split('\n\n');
    // 12 ikoi x 12 salutations (+ Ikos 1 repeated) less the three the edition lacks
    expect(paras.where((p) => p.startsWith('Jesus, ')).length, 165);
    expect(jesus, isNot(contains('astonish-ment')));
    expect(jesus, contains("angels’ astonishment!"));
  });

  test('the preparation order and the canons: key sections in order', () {
    final p = pr.firstWhere((r) => r['uid'] == preparation)['text_prayers'] as String;
    final order = ['Psalm 22', 'Psalm 23', 'Psalm 115', 'Troparia, tone 8',
        'Psalm 50', 'The Canon for Holy Communion', 'Ode IX', 'Troparia, tone 6',
        'A Prayer of Basil the Great, 1',
        'A Prayer of Our Father among the Saints, John Chrysostom, 2',
        'Another Prayer of John Damascene, 10', 'Another Prayer of Chrysostom'];
    final h = headings(p);
    expect(order.map(h.indexOf).toList(), orderedEquals([...order.map(h.indexOf)]..sort()));
    expect(order.every(h.contains), isTrue);
    expect(after(p, 'Another Prayer of Chrysostom'), startsWith('I believe, O Lord, and I confess'));
    final c = pr.firstWhere((r) => (r['name_prayers'] as String).startsWith('Three Canons'))['text_prayers'] as String;
    for (final ode in ['Ode I', 'Ode III', 'Ode IV', 'Ode V', 'Ode VI', 'Ode VII', 'Ode VIII', 'Ode IX']) {
      expect(headings(c), contains(ode));
    }
    expect(c, isNot(contains('Thrice. Sessional Hymn')));
    // the Ode VI irmos runs on past its colon, in both canons
    for (final html in [c, p]) {
      expect(html, contains('compassion: From corruption raise me up, O God.'));
    }
    expect(c, contains('before receiving Holy Communion. They may, however, be read'));
  });

  test('every note discloses its own differences from the Russian', () {
    String note(String uid) =>
        [...pr, ...ak].firstWhere((r) => r['uid'] == uid)['src_note'] as String;
    expect(note(morning), contains('the Optina Elders come before the commemoration'));
    expect(note(morning), contains('for travellers and those in service'));
    expect(note(evening), contains('St Peter of the Studium'));
    expect(note(preparation), contains('twelve times'));
    expect(note(thanksgiving), contains('Liturgy of St James'));
    expect(note(akJesus), contains('Ikos 1, 6 and 11'));
    expect(note(akJesus), contains('prayer, troparion and kontakion'));
    expect(note(akTheotokos), contains('prayers after the akathist'));
    final canons = pr.firstWhere(
        (r) => (r['name_prayers'] as String).startsWith('Three Canons'))['src_note'] as String;
    expect(canons, contains('Canon of Compunction'));
    expect(canons, contains('an akathist to a saint or feast'));
    for (final uid in [morning, evening, preparation]) {
      expect(note(uid), contains('Paschal'));
    }
  });

  test('the morning prayers follow the Russian order at the end', () {
    final m = pr.first['text_prayers'] as String;
    final cross = m.indexOf('Troparion to the Cross');
    final finalPrayer = m.indexOf('Final Prayer');
    final optina = m.indexOf('A Morning Prayer of the Optina Elders');
    final living = m.indexOf('For the Living');
    expect(cross, greaterThan(0));
    expect([cross, finalPrayer, optina, living],
        orderedEquals([cross, finalPrayer, optina, living]..sort()));
  });
}
