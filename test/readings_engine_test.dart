// The computed readings (years the database does not store).
//
// * The Dart engine is a port of the reference model in tool/lectionary/; the
//   fixture holds the reference's output for 2027–2034, so any drift between the
//   two fails here.
// * Against the stored years themselves the engine must reproduce the books.
// * It must never leave a day without readings.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/calendar/readings_engine.dart';
import 'package:orthodox_way/data/database.dart';

import 'support/test_database.dart';

final _link = RegExp(
    r'<a href="activity-run://GospelReadingActivityHost\?name=([^"]*)">[^<]*</a>');

List<String> _cites(String html) =>
    [for (final m in _link.allMatches(html)) m.group(1)!];

String _iso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

void main() {
  final engine = ReadingsEngine.fromGzip(
      File(ReadingsEngine.assetPath).readAsBytesSync());

  test('matches the reference model day for day (2027–2034)', () {
    final fixture = jsonDecode(utf8.decode(gzip.decode(
            File('test/fixtures/readings_engine_fixture.json.gz').readAsBytesSync())))
        as Map<String, dynamic>;
    final html = fixture['html'] as Map<String, dynamic>;
    final cites = fixture['cites'] as Map<String, dynamic>;
    final wrong = <String>[];
    for (final e in cites.entries) {
      final d = DateTime.parse(e.key);
      if (_cites(engine.html(d)).join(';') != e.value) wrong.add(e.key);
    }
    expect(wrong, isEmpty, reason: 'citations differ on ${wrong.take(10)}');
    for (final e in html.entries) {
      expect(engine.html(DateTime.parse(e.key)), e.value, reason: e.key);
    }
  });

  test('never leaves a day empty (2027–2099)', () {
    final empty = <String>[];
    for (var d = DateTime.utc(2027, 1, 1);
        d.year < 2100;
        d = d.add(const Duration(days: 1))) {
      if (_cites(engine.html(d)).isEmpty) empty.add(_iso(d));
    }
    expect(empty, isEmpty, reason: empty.take(10).join(', '));
  });

  test('January 2027: the winter count after Theophany', () {
    // Four weeks between Theophany and the Publican (21 Feb 2027): the weeks
    // read are 30, 31, 32, 33 — Hebrews and James, then 1 Peter.
    expect(_cites(engine.html(DateTime(2027, 1, 25))),
        containsAll(['Евр.,VIII:7-13', 'Мк.,VIII:11-21']));
    expect(_cites(engine.html(DateTime(2027, 2, 17))),
        containsAll(['1 Пет.,IV:1-11', 'Мк.,XII:28-37']));
    // Zacchaeus Sunday, the last before the Publican.
    expect(_cites(engine.html(DateTime(2027, 2, 14))),
        containsAll(['1 Тим.,IV:9-15', 'Лк.,XIX:1-10']));
  });

  group('against the stored years', () {
    setUpAll(() async => TestDatabase.open());

    test('reproduces the stored citations on most days', () async {
      final db = AppDatabase.instance.db;
      var days = 0, exact = 0, hit = 0, total = 0;
      for (var y = 2022; y <= 2026; y++) {
        for (final r in await db.query('data_calendar', columns: ['month', 'day', 'gr$y'])) {
          final m = r['month'] as int, d = r['day'] as int;
          final date = DateTime(y, m, d);
          if (date.month != m) continue; // 29 Feb outside a leap year
          final truth = _cites((r['gr$y'] as String?) ?? '').toSet();
          if (truth.isEmpty) continue;
          final got = _cites(engine.html(date)).toSet();
          days++;
          if (got.length == truth.length && got.containsAll(truth)) exact++;
          hit += got.intersection(truth).length;
          total += truth.length;
        }
      }
      // In-sample (the tables were learned from these years): a floor, so a
      // broken rule shows up as a drop.
      expect(exact / days, greaterThan(0.78), reason: 'exact $exact/$days');
      expect(hit / total, greaterThan(0.93), reason: 'recall $hit/$total');
    });
  });
}
