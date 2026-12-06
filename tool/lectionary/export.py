"""Train the readings model on every stored year and write what the app ships:

    python -I tool/lectionary/export.py <calendar.db>

  assets/db/lectionary.json.gz                   the tables ReadingsEngine reads
  test/fixtures/readings_engine_fixture.json.gz  the model's own output for
                                                 2027-2034, which the Dart port
                                                 must reproduce exactly
Run from the repository root.
"""
import datetime as dt, gzip, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import model as E  # noqa: E402

sys.stdout.reconfigure(encoding='utf-8')
M = E.train(list(E.YEARS))


def canon(seg):
    """One label style for every year: 'Утр. -', 'Лит. -'."""
    seg = re.sub(r'^(Утр|Лит)\.[ \t]*[-–][ \t]*', r'\1. - ', seg)
    return '\n'.join(line.rstrip() for line in seg.split('\n'))


def kstr(n):
    return '|'.join(n) if isinstance(n, tuple) else 'T:' + n


def segs_out(segs):
    return [[kstr(E.ckey(s)), canon(s)] for s in segs]


def write_gz(path, obj):
    raw = json.dumps(obj, ensure_ascii=False, separators=(',', ':'), sort_keys=True)
    with gzip.GzipFile(path, 'wb', compresslevel=9, mtime=0) as g:
        g.write(raw.encode('utf-8'))
    print(path, os.path.getsize(path), 'bytes')


ep = {f'{k[0]}|{k[1]}': E.top(cnt) for k, cnt in M['ep'].items() if cnt}
go = {f'{k[0][0]}{k[0][1]}|{k[1]}': E.top(cnt) for k, cnt in M['go'].items() if cnt}
off, off_pair = {}, {}
for o in sorted(M['off_segs']):
    keep = [(n, M['raw_of'][n]) for n, ys in M['off_segs'][o].items() if len(ys) >= 2]
    off[str(o)] = [[kstr(n), canon(raw)] for n, raw in keep]
    if -70 <= o <= -50:
        for n, raw in keep:
            if isinstance(n, tuple) and len(n) == 2 and E.label(raw) in E.CYCLE_LABELS and E.lit_pair(raw):
                off_pair[str(o)] = list(E.lit_pair(raw))
                break
used = set(ep.values()) | set(go.values()) | {x for p in off_pair.values() for x in p}
menaion, feast = {}, {}
for (m, d) in sorted({(x.month, x.day) for x, _ in E.ALL}):
    menaion[f'{m}-{d}'] = {'w': segs_out(E.menaion_raw(m, d, False, M)),
                           's': segs_out(E.menaion_raw(m, d, True, M))}
    feast[f'{m}-{d}'] = [E.feast_md(m, d, False, M), E.feast_md(m, d, True, M)]
    if (m, d) in E.EVE_WINDOWS:      # the eve fell on a Saturday or Sunday
        menaion[f'{m}-{d}'].update(wa=segs_out(E.menaion_raw(m, d, False, M, True)),
                                   sa=segs_out(E.menaion_raw(m, d, True, M, True)))
        feast[f'{m}-{d}'] += [E.feast_md(m, d, False, M, True), E.feast_md(m, d, True, M, True)]
write_gz('assets/db/lectionary.json.gz', dict(
    version=1, years=list(E.YEARS), ep=ep, go=go,
    anchors={x: E.link(x) for x in sorted(used)}, off=off, offPair=off_pair,
    matins={str(k): canon(v) for k, v in sorted(M['matins'].items())},
    specials={k: canon(v) for k, v in M['specials'].items()},
    menaion=menaion, feast=feast))

fixture = {'html': {}, 'cites': {}}
day = dt.date(2027, 1, 1)
while day <= dt.date(2034, 12, 31):
    segs = E.predict(day, M)
    if day <= dt.date(2027, 3, 31):
        fixture['html'][day.isoformat()] = '\r\n\r\n'.join(
            canon(s).replace('\n', '\r\n') for s in segs)
    fixture['cites'][day.isoformat()] = ';'.join(x for s in segs for x in E.cites(s))
    day += dt.timedelta(days=1)
write_gz('test/fixtures/readings_engine_fixture.json.gz', fixture)
empty = [k for k, v in fixture['cites'].items() if not v]
print('days without readings, 2027-2034:', len(empty))
