// The lectionary engine (lib/calendar/lectionary.dart) computes the St Theophan
// daily-thought id (tf) for any year from the movable cycle, so the calendar
// never runs out once the precomputed per-year columns end. This proves the
// computation against the bundled DB's stored 2022-2026 tf columns: it matches
// the stored id (or one of the two ids on the days the upstream data itself
// marks with '#') on the overwhelming majority of days, makes zero systematic
// errors, and abstains (returns null) rather than guess on the genuinely
// ambiguous отступка swing weeks and the winter Богоявленская window. It also
// proves out-of-window years compute in-range ids.
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/calendar/lectionary.dart';
import 'package:orthodox_way/calendar/pascha.dart';
import 'package:orthodox_way/data/database.dart';
import 'package:orthodox_way/data/repository.dart';

import 'support/test_database.dart';

void main() {
  setUpAll(() async => TestDatabase.open());

  // Parse a stored tf cell into its id list ([] for empty/'#'/'0').
  List<int> parseTf(String? s) {
    final t = (s ?? '').trim();
    if (t.isEmpty || t == '#' || t == '0') return const [];
    return [
      for (final p in t.split('#'))
        if (int.tryParse(p) != null) int.parse(p)
    ];
  }

  Future<List<({DateTime date, List<int> tf})>> storedDays() async {
    final db = AppDatabase.instance.db;
    final out = <({DateTime date, List<int> tf})>[];
    for (var y = 2022; y <= 2026; y++) {
      final rows =
          await db.query('data_calendar', columns: ['month', 'day', 'tf$y']);
      for (final r in rows) {
        final month = r['month'] as int, day = r['day'] as int;
        if (month == 2 && day == 29 && DateTime(y, 3, 0).day != 29) continue;
        out.add((date: DateTime(y, month, day), tf: parseTf(r['tf$y'] as String?)));
      }
    }
    return out;
  }

  group('tf (Theophan thought) is computed from the movable cycle', () {
    test('matches stored 2022-2026 with zero systematic errors', () async {
      final days = await storedDays();
      var exact = 0, component = 0, abstain = 0;
      final wrong = <String>[];
      for (final d in days) {
        final got = Lectionary.theophanId(d.date);
        if (d.tf.isEmpty) continue; // stored had none — anything we return is fine
        if (got == null) {
          abstain++;
        } else if (d.tf.length == 1 && got == d.tf.first) {
          exact++;
        } else if (d.tf.contains(got)) {
          component++;
        } else {
          wrong.add('${d.date.toIso8601String().substring(0, 10)} '
              'stored=${d.tf} got=$got');
        }
      }
      // Two known single-year feast displacements remain, where the computed
      // ряд-position thought is itself defensible and the DB wins in-window:
      // 2023-08-02 (St Elijah) and 2024-09-13 (an Exaltation-forefeast edge).
      expect(wrong.length, lessThanOrEqualTo(2),
          reason: 'unexpected systematic tf errors:\n${wrong.join('\n')}');
      // The clean bands + computed autumn must carry the large majority.
      expect(exact + component, greaterThan(1350),
          reason: 'exact=$exact component=$component abstain=$abstain');
      // Sanity: we do abstain on the genuinely ambiguous zones (not "match all").
      expect(abstain, greaterThan(150));
    });

    // The blind spot a review caught: on days the stored data leaves BLANK the engine
    // may still speak (a position-correct thought upstream omitted) — that is fine,
    // but it must never (a) exceed a bounded count, nor (b) re-fire a
    // feast-embedded thought (e.g. the Transfiguration meditation, id 218) on an
    // ordinary day. Both guard against exactly the -54/218 duplication class.
    test('on stored-blank days the engine never re-fires a feast thought', () async {
      const feastEmbedded = {218, 227, 257, 259, 325}; // fixed ids in the ряд range
      final days = await storedDays();
      var emitOnBlank = 0;
      final feastOffDay = <String>[];
      for (final d in days) {
        if (d.tf.isNotEmpty) continue; // only the stored-blank days
        final got = Lectionary.theophanId(d.date);
        if (got == null) continue;
        emitOnBlank++;
        if (feastEmbedded.contains(got)) {
          feastOffDay.add('${d.date.toIso8601String().substring(0, 10)} -> $got');
        }
      }
      expect(feastOffDay, isEmpty,
          reason: 'feast-embedded thought shown on an ordinary day:\n'
              '${feastOffDay.join('\n')}');
      // Bounded: a regression that made the bands speak far more loudly trips this.
      expect(emitOnBlank, lessThanOrEqualTo(90));
    });

    test('the pre-Lent..All Saints band is exactly 87 + Pascha offset', () {
      final p = Pascha.easter(2025); // 2025-04-20
      // Offset via the constructor (normalises day overflow at local midnight)
      // rather than Duration arithmetic, which drifts an hour across a DST edge.
      DateTime off(int days) => DateTime(p.year, p.month, p.day + days);
      // Pascha day -> 87; Мытаря (Pascha-70) -> 17; All Saints (Pascha+56) -> 143.
      expect(Lectionary.theophanId(p), 87);
      expect(Lectionary.theophanId(off(-70)), 17);
      expect(Lectionary.theophanId(off(56)), 143);
      expect(Lectionary.theophanId(off(7)), 94); // Фомина
    });

    test('great fixed feasts carry their dedicated thought every year', () {
      for (final y in [2027, 2028, 2030]) {
        expect(Lectionary.theophanId(DateTime(y, 1, 7)), 353); // Рождество
        expect(Lectionary.theophanId(DateTime(y, 1, 19)), 6); // Богоявление
        expect(Lectionary.theophanId(DateTime(y, 8, 19)), 218); // Преображение
        expect(Lectionary.theophanId(DateTime(y, 8, 28)), 227); // Успение
      }
    });

    test('end-to-end: an out-of-window day view carries a real thought', () async {
      // A plain Sunday after Pentecost in 2028 (out of window) must resolve to a
      // computed id AND a real think_feofan row — the whole seam, not just the id.
      final pascha2028 = Pascha.easter(2028);
      final sunday = DateTime(pascha2028.year, pascha2028.month, pascha2028.day + 63);
      final info = await Repository.instance.dayInfo(sunday);
      expect(info, isNotNull);
      expect(info!.feofanId, greaterThan(0),
          reason: 'out-of-window day should compute a Theophan id');
      final row = await Repository.instance.feofan(info.feofanId);
      expect(row, isNotNull);
      expect((row!.text ?? '').trim(), isNotEmpty,
          reason: 'the computed id must map to a real thought text');
      // In-window years keep using the stored column verbatim (DB override).
      final inWindow = await Repository.instance.dayInfo(DateTime(2026, 4, 12));
      expect(inWindow!.feofanId, 87); // stored tf on Pascha 2026
    });

    test('out-of-window years compute in-range ids (never run out)', () {
      for (final y in [2027, 2028, 2035]) {
        var computed = 0;
        for (var doy = 0; doy < 365; doy++) {
          final d = DateTime(y, 1, 1).add(Duration(days: doy));
          final id = Lectionary.theophanId(d);
          if (id != null) {
            expect(id, inInclusiveRange(1, 353),
                reason: 'out-of-range tf id $id on $d');
            computed++;
          }
        }
        // Most of the year is computed (the rest safely abstains).
        expect(computed, greaterThan(280), reason: 'year $y computed only $computed');
      }
    });
  });
}
