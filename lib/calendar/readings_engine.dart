import 'dart:convert';

import 'package:archive/archive.dart' show GZipDecoder;
import 'package:flutter/services.dart' show rootBundle;

import 'pascha.dart';

/// Computes the day's Scripture readings (the `gr` HTML) for years the
/// database does not store. The policy is "stored data first, computed
/// otherwise": [Repository] shows the stored cell whenever the DB has the year,
/// and asks this engine only outside that window, so the calendar never runs
/// out of readings.
///
/// **How it works.** A day's readings are layers recombined by the Typikon:
///
/// * the **cycle** reading: the Triodion and Pentecostarion keyed by the offset
///   from Pascha; after Pentecost the Epistle by the week count and the Gospel by
///   the Lukan count (the jump comes on the Monday after the Sunday after the
///   Exaltation); after Theophany the weeks are counted back from the Publican
///   (33, 32, 31, 30 …, with the 17th week inserted before the 32nd in a long
///   winter);
/// * the **Sunday matins Gospel**, the 11-week resurrection cycle;
/// * the **Menaion** (fixed civil date): the saints' readings and notes;
/// * the **date-window commemorations** (Sundays and Saturdays before/after the
///   Nativity, Theophany and the Exaltation, the Forefathers, the Fathers of the
///   Councils);
/// * **displacement**: a feast's own Liturgy readings replace the day's cycle
///   reading, which moves to the day before (or after, when the day before is a
///   Sunday or another feast), "под зачало".
///
/// The tables (week readings, offsets, Menaion per date, feast flags) are learned
/// from the stored years by `tool/lectionary/` and shipped as the asset
/// [assetPath]; this class holds only the rules. Held out a year at a time, the
/// engine reproduces about 77% of stored days exactly and 92–93% of their
/// citations, and never leaves a day empty.
///
/// All dates are new-style (Gregorian civil), computed at UTC midnight.
class ReadingsEngine {
  ReadingsEngine(Map<String, dynamic> model)
      : _ep = _strMap(model['ep']),
        _go = _strMap(model['go']),
        _anchors = _strMap(model['anchors']),
        _off = {
          for (final e in (model['off'] as Map).entries)
            int.parse(e.key as String): _segs(e.value),
        },
        _offPair = {
          for (final e in (model['offPair'] as Map).entries)
            int.parse(e.key as String):
                ((e.value as List)[0] as String, (e.value as List)[1] as String),
        },
        _matins = {
          for (final e in (model['matins'] as Map).entries)
            int.parse(e.key as String): e.value as String,
        },
        _specials = _strMap(model['specials']),
        _menaion = {
          for (final e in (model['menaion'] as Map).entries)
            e.key as String: {
              for (final v in (e.value as Map).entries)
                v.key as String: _segs(v.value),
            },
        },
        _feast = {
          for (final e in (model['feast'] as Map).entries)
            e.key as String: [for (final f in e.value as List) f as bool],
        };

  /// The learned tables, gzipped JSON.
  static const assetPath = 'assets/db/lectionary.json.gz';

  static ReadingsEngine? _instance;

  /// The engine over the bundled tables, loaded once.
  static Future<ReadingsEngine> load() async {
    final cached = _instance;
    if (cached != null) return cached;
    final data = await rootBundle.load(assetPath);
    final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    return _instance = fromGzip(bytes);
  }

  static ReadingsEngine fromGzip(List<int> bytes) => ReadingsEngine(
        jsonDecode(utf8.decode(GZipDecoder().decodeBytes(bytes))) as Map<String, dynamic>,
      );

  final Map<String, String> _ep;
  final Map<String, String> _go;
  final Map<String, String> _anchors;
  final Map<int, List<_Seg>> _off;
  final Map<int, (String, String)> _offPair;
  final Map<int, String> _matins;
  final Map<String, String> _specials;
  /// Per date: 'w' weekday / 's' Sunday, plus 'wa' / 'sa' around the Nativity
  /// and Theophany eves for years whose eve falls on a Saturday or Sunday.
  final Map<String, Map<String, List<_Seg>>> _menaion;

  /// Per date: [weekday, Sunday] (+ [weekday, Sunday] for a weekend eve).
  final Map<String, List<bool>> _feast;

  static Map<String, String> _strMap(Object? m) =>
      {for (final e in (m as Map).entries) e.key as String: e.value as String};

  static List<_Seg> _segs(Object? l) => [
        for (final s in l as List)
          _Seg((s as List)[0] as String, s[1] as String),
      ];

  /// The day's readings as stored-format HTML (CRLF lines, blank-line blocks).
  String html(DateTime date) =>
      _predict(_u(date)).map((s) => s.raw.replaceAll('\n', '\r\n')).join('\r\n\r\n');

  // ------------------------------------------------------------ calendar keys

  static DateTime _u(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  static int _days(DateTime a, DateTime b) => b.difference(a).inDays;
  static DateTime _add(DateTime d, int n) => d.add(Duration(days: n));
  static int _fdiv(int a, int b) => (a / b).floor();
  static DateTime _pascha(int y) => _u(Pascha.easter(y));

  static DateTime _govPascha(DateTime d) {
    final p = _pascha(d.year);
    return !d.isBefore(p) ? p : _pascha(d.year - 1);
  }

  static DateTime _nextPascha(DateTime d) {
    final p = _pascha(d.year);
    return !d.isAfter(p) ? p : _pascha(d.year + 1);
  }

  /// Sun=0 … Sat=6.
  static int _wd(DateTime d) => d.weekday % 7;
  static DateTime _govSunday(DateTime d) => _add(d, -_wd(d));

  /// 'P' Pentecostarion (Pascha … All Saints), 'T' Triodion (Publican … Holy
  /// Saturday), 'O' otherwise.
  static String _season(DateTime d) {
    final off = _days(_govPascha(d), d);
    final toNext = _days(_nextPascha(d), d);
    if (off >= 0 && off <= 56) return 'P';
    if (toNext >= -70 && toNext <= -1) return 'T';
    return 'O';
  }

  static int? _paschaOffset(DateTime d) => switch (_season(d)) {
        'T' => _days(_nextPascha(d), d),
        'P' => _days(_govPascha(d), d),
        _ => null,
      };

  /// Week after All Saints, Sunday-started, All Saints week = 1.
  static int _matthewWeek(DateTime d) =>
      _fdiv(_days(_add(_govPascha(d), 56), _govSunday(d)), 7) + 1;

  static DateTime _sundayAfterExaltation(DateTime d) {
    final exalt = DateTime.utc(_govPascha(d).year, 9, 27);
    final delta = (7 - _wd(exalt)) % 7;
    return _add(exalt, delta == 0 ? 7 : delta);
  }

  /// Gospel key: ('M', week) until the Lukan jump, then ('L', n).
  static (String, int) _lukeWeek(DateTime d) {
    final sae = _sundayAfterExaltation(d);
    final n = _wd(d) == 0
        ? _fdiv(_days(sae, d), 7)
        : _fdiv(_days(sae, _govSunday(d)), 7) + 1;
    return n >= 1 ? ('L', n) : ('M', _matthewWeek(d));
  }

  static int _backFromPublican(DateTime d) =>
      _fdiv(_days(_govSunday(d), _add(_nextPascha(d), -70)), 7);

  static DateTime _theophanySunday(DateTime d) {
    final th = DateTime.utc(_nextPascha(d).year, 1, 19);
    return _add(th, (7 - _wd(th)) % 7);
  }

  static bool _winterAfterTheophany(DateTime d) {
    if (!d.isBefore(_add(_nextPascha(d), -70))) return false;
    final th = DateTime.utc(_nextPascha(d).year, 1, 19);
    return _wd(d) != 0 ? d.isAfter(th) : d.isAfter(_theophanySunday(d));
  }

  static List<int> _winterWeeks(DateTime d) {
    final n = _fdiv(_days(_theophanySunday(d), _add(_nextPascha(d), -70)), 7);
    return n >= 5
        ? const [33, 32, 17, 31, 30, 29, 28, 27]
        : const [33, 32, 31, 30, 29, 28, 27, 26];
  }

  /// (epistle key, gospel key) into the week tables.
  static ((int, int), ((String, int), int)) _cycleKeys(DateTime d) {
    final w = _wd(d);
    if (_winterAfterTheophany(d)) {
      final b = _backFromPublican(d);
      final seq = _winterWeeks(d);
      if (w != 0 && _govSunday(d).isBefore(_theophanySunday(d))) {
        // The days between Theophany and the next Sunday keep the running
        // count, capped at the 33rd week — and at the 32nd when the week after
        // is already the last before the Publican.
        final wk = [_matthewWeek(d) + 1, b > 2 ? 33 : 32].reduce((a, c) => a < c ? a : c);
        return ((wk - 1, w), (wk >= 18 ? ('L', wk - 17) : ('M', wk - 1), w));
      }
      if (w == 0) {
        final s = seq[b];
        return ((s, 0), (s >= 18 ? ('L', s - 17) : ('M', s), 0));
      }
      final wk = seq[b - 1];
      return ((wk - 1, w), (wk >= 18 ? ('L', wk - 17) : ('M', wk - 1), w));
    }
    return ((_matthewWeek(d), w), (_lukeWeek(d), w));
  }

  static int _matinsNumber(DateTime d) {
    final k = _fdiv(_days(_add(_govPascha(d), 49), d), 7);
    return (k - 1) % 11 + 1;
  }

  static bool _hasDailyCycle(DateTime d) {
    final s = _season(d);
    return s == 'O' || (s == 'T' && _paschaOffset(d)! <= -50);
  }

  // ------------------------------------------------------------ segments

  static final _link = RegExp(
      r'<a href="activity-run://GospelReadingActivityHost\?name=([^"]*)">[^<]*</a>');

  static List<String> _cites(String raw) =>
      [for (final m in _link.allMatches(raw)) m.group(1)!];

  static String _label(String raw) {
    var t = raw.split('\n').first.replaceAll(_link, '');
    t = t.replaceAll('–', '-').replaceAll('—', '-');
    t = t.replaceAll(RegExp(r'\s*-\s*'), '-');
    t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t.replaceAll(RegExp(r'^[ ,]+|[ ,]+$'), '');
  }

  static bool _isSundayMatins(String raw) =>
      RegExp(r'Ев\.\s*\d+-е').hasMatch(_label(raw));

  static final _gospel = RegExp(r'^(Мф|Мк|Лк|Ин)\.,');

  static (String, String)? _litPair(String raw) {
    final cs = _cites(raw);
    if (cs.length != 2) return null;
    final eps = cs.where((c) => !_gospel.hasMatch(c)).toList();
    final gos = cs.where((c) => _gospel.hasMatch(c)).toList();
    return eps.length == 1 && gos.length == 1 ? (eps[0], gos[0]) : null;
  }

  String _anchor(String c) =>
      _anchors[c] ??
      '<a href="activity-run://GospelReadingActivityHost?name=$c">$c</a>';

  _Seg _pairSeg(String label, (String, String) p) => _Seg(
        '${p.$1}|${p.$2}',
        [if (label.isNotEmpty) label, _anchor(p.$1), _anchor(p.$2)].join('\n'),
      );

  // ------------------------------------------------------------ the rules

  /// Feasts of the Lord, which replace the Sunday readings.
  static const _lord = {107, 119, 819, 927};

  static const _acc = {
    1: 'понедельник', 2: 'вторник', 3: 'среду',
    4: 'четверг', 5: 'пятницу', 6: 'субботу',
  };

  /// No Menaion readings: Lazarus Saturday … Bright Saturday, Ascension,
  /// Pentecost, Holy Spirit Monday (the Annunciation excepted).
  static bool _menaionSuppressed(DateTime d) {
    final o = _paschaOffset(d);
    if (o == null || (d.month == 4 && d.day == 7)) return false;
    return (o >= -8 && o <= 6) || o == 39 || o == 49 || o == 50;
  }

  static String _md(DateTime d) => '${d.month}-${d.day}';

  /// The days around the Nativity and Theophany eves are laid out differently
  /// when the eve falls on a Saturday or Sunday (the Royal Hours move to the
  /// Friday); their Menaion is learned from a year whose eve fell the same way.
  static bool _alt(DateTime d) {
    if (d.month != 1) return false;
    final eveDay = d.day >= 2 && d.day <= 7
        ? 6
        : d.day >= 14 && d.day <= 20
            ? 18
            : 0;
    if (eveDay == 0) return false;
    final w = _wd(DateTime.utc(d.year, 1, eveDay));
    return w == 0 || w == 6;
  }

  List<_Seg> _fixedFor(DateTime d) {
    if (_menaionSuppressed(d)) return const [];
    final entry = _menaion[_md(d)];
    if (entry == null) return const [];
    final sunday = _wd(d) == 0;
    final segs = entry['${sunday ? 's' : 'w'}${_alt(d) ? 'a' : ''}'] ?? const <_Seg>[];
    if (!sunday) return segs;
    return [
      for (final s in segs)
        if (!_label(s.raw).startsWith('Утр') && !_label(s.raw).startsWith('* Если')) s,
    ];
  }

  bool _isFeast(DateTime d) {
    final f = _feast[_md(d)];
    if (f == null) return false;
    final i = (_wd(d) == 0 ? 1 : 0) + (_alt(d) && f.length > 2 ? 2 : 0);
    return f[i];
  }

  (String, String)? _cyclePair(DateTime d) {
    final s = _season(d);
    if (s == 'T' && _hasDailyCycle(d)) return _offPair[_paschaOffset(d)];
    if (s != 'O') return null;
    final (ek, gk) = _cycleKeys(d);
    var e = _ep['${ek.$1}|${ek.$2}'];
    var g = _go['${gk.$1.$1}${gk.$1.$2}|${gk.$2}'];
    // Never leave a day without its reading: the nearest earlier week.
    for (var back = 1; back < 4 && (e == null || g == null); back++) {
      e ??= _ep['${ek.$1 - back}|${ek.$2}'];
      g ??= _go['${gk.$1.$1}${gk.$1.$2 - back}|${gk.$2}'];
    }
    return e != null && g != null ? (e, g) : null;
  }

  /// A neighbour's cycle reading moved here: (neighbour, pair, forward?).
  (DateTime, (String, String), bool)? _displacedInto(DateTime d) {
    if (!_hasDailyCycle(d) || _wd(d) == 0 || _isFeast(d)) return null;
    final nxt = _add(d, 1), prv = _add(d, -1);
    if (_hasDailyCycle(nxt) && _wd(nxt) != 0 && _isFeast(nxt)) {
      final p = _cyclePair(nxt);
      if (p != null) return (nxt, p, false);
    }
    if (_hasDailyCycle(prv) && _wd(prv) != 0 && _isFeast(prv)) {
      final pp = _add(prv, -1);
      final prevOk = _wd(pp) != 0 && _hasDailyCycle(pp) && !_isFeast(pp);
      if (!prevOk) {
        final p = _cyclePair(prv);
        if (p != null) return (prv, p, true);
      }
    }
    return null;
  }

  List<_Seg> _predict(DateTime d) {
    final s = _season(d);
    final w = _wd(d);
    var fixed = _fixedFor(d);
    if (s != 'O') {
      final key = _paschaOffset(d)!;
      final fixedKeys = {for (final f in fixed) f.key};
      var cyc = [
        for (final c in _off[key] ?? const <_Seg>[])
          if (!fixedKeys.contains(c.key)) c,
      ];
      if (s == 'T') {
        cyc = [for (final c in cyc) if (!_isSundayMatins(c.raw)) c];
        if (w == 0 && key < -7) {
          final m = _matins[_matinsNumber(d)];
          if (m != null) cyc.insert(0, _Seg('', m));
        }
        if (_hasDailyCycle(d) && w != 0) {
          final own = _cyclePair(d);
          if (own != null && _isFeast(d)) {
            cyc = [for (final c in cyc) if (_litPair(c.raw) != own) c];
          }
          final mv = _displacedInto(d);
          if (mv != null) {
            cyc.add(_pairSeg('и за ${_acc[_wd(mv.$1)]} (под зачало):', mv.$2));
          }
        }
      }
      return [...cyc, ...fixed];
    }

    final segs = <_Seg>[];
    final md = d.month * 100 + d.day;
    final sunday = w == 0;
    final feast = _isFeast(d);
    final lordFeast = feast && _lord.contains(md);
    if (sunday && !lordFeast) {
      final m = _matins[_matinsNumber(d)];
      if (m != null) segs.add(_Seg('', m));
    }
    final own = _cyclePair(d);
    final sp = _special(d);
    final spRaw = sp == null ? null : _specials[sp.name];
    if (sp != null && spRaw != null && !lordFeast) {
      final spSeg = _Seg('', spRaw);
      fixed = [for (final f in fixed) if (!_cites(f.raw).contains(sp.cite)) f];
      switch (sp.mode) {
        case _Mode.replace:
          return [...segs, spSeg, ...fixed];
        case _Mode.first:
          segs.add(spSeg);
          if (own != null) segs.add(_pairSeg('Ряд.:', own));
          return [...segs, ...fixed];
        case _Mode.after:
          if (own != null) segs.add(_pairSeg('Лит. -', own));
          return [...segs, spSeg, ...fixed];
      }
    }
    if (own != null && (!feast || (sunday && !_lord.contains(md)))) {
      final mv = _displacedInto(d);
      if (mv != null && mv.$3) {
        segs.add(_pairSeg('', mv.$2));
        segs.add(_pairSeg(
            '-за ${_acc[_wd(mv.$1)]} и за ${_acc[w]} (под зачало):', own));
      } else {
        segs.add(_pairSeg('Лит. -', own));
        if (mv != null) {
          segs.add(_pairSeg('и за ${_acc[_wd(mv.$1)]} (под зачало):', mv.$2));
        }
      }
    }
    return [...segs, ...fixed];
  }

  // ------------------------------------------------------------ date windows

  static const _specialRules = [
    _Special('forefathers', 0, 1224, 1230, 'Кол.,III:4-11', _Mode.replace),
    _Special('sun-before-nativity', 0, 1231, 106, 'Евр.,XI:9-10,17-23,32-40', _Mode.replace),
    _Special('sat-before-nativity', 6, 1231, 106, 'Гал.,III:8-12', _Mode.first),
    _Special('sun-after-nativity', 0, 108, 113, 'Гал.,I:11-19', _Mode.replace),
    _Special('sat-after-nativity', 6, 108, 113, '1 Тим.,VI:11-16', _Mode.first),
    _Special('sun-before-theophany', 0, 113, 118, '2 Тим.,IV:5-8', _Mode.replace),
    _Special('sat-before-theophany', 6, 113, 118, '1 Тим.,III:14-IV:5', _Mode.first),
    _Special('sun-after-theophany', 0, 120, 126, 'Еф.,IV:7-13', _Mode.replace),
    _Special('sat-after-theophany', 6, 120, 126, 'Еф.,VI:10-17', _Mode.first),
    _Special('fathers-six-councils', 0, 726, 801, 'Евр.,XIII:7-16', _Mode.after),
    _Special('sun-before-exaltation', 0, 920, 926, 'Гал.,VI:11-18', _Mode.first),
    _Special('sat-before-exaltation', 6, 920, 926, '1 Кор.,II:6-9', _Mode.first),
    _Special('sun-after-exaltation', 0, 928, 1004, 'Гал.,II:16-20', _Mode.first),
    _Special('sat-after-exaltation', 6, 928, 1004, '1 Кор.,I:26-29', _Mode.first),
    _Special('fathers-seventh-council', 0, 1022, 1028, 'Евр.,XIII:7-16', _Mode.after),
  ];

  static _Special? _special(DateTime d) {
    final md = d.month * 100 + d.day;
    for (final sp in _specialRules) {
      if (_wd(d) != sp.weekday) continue;
      final inWindow = sp.first <= sp.last
          ? md >= sp.first && md <= sp.last
          : md >= sp.first || md <= sp.last; // wraps over the new year
      if (inWindow) return sp;
    }
    return null;
  }
}

class _Seg {
  const _Seg(this.key, this.raw);
  final String key;
  final String raw;
}

enum _Mode { replace, first, after }

class _Special {
  const _Special(this.name, this.weekday, this.first, this.last, this.cite, this.mode);
  final String name;
  final int weekday;
  final int first;
  final int last;
  final String cite;
  final _Mode mode;
}
