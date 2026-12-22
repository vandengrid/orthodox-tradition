"""Translations of the reference content (saints' lives first) into other languages.

The Russian text stays in the original tables; each translated table gets a sibling
``<table>_l10n`` keyed by ``(_id, lang)``. Translations are kept as one text file per
entry per language under ``content/l10n/<table>/<lang>/<id>.txt`` and built into the
bundled ``assets/db/calendar.db.gz``. See ``docs/translation/README.md``.

Commands:

  prepare --table description_holiday --lang en --month 10 [--month 11 ...] [--out DIR]
      Write one work file per entry linked from those months' calendar and not yet
      translated: the Russian text, its ru_sha1, and the English calendar line.
  verse BOOK CH[:V[-V]]
      Print verses from the app's English Bible (Brenton OT / KJV NT).
  check [--lang en] [--table description_holiday]
      Validate the translation files; non-zero exit on an error.
  build [--allow-stale]
      Apply content/corrections to the Russian, rebuild every <table>_l10n from
      content/l10n, and rewrite calendar.db.gz if anything changed.
      Bump AppDatabase._dbVersion afterwards.
  rehash --ids 1422,1383
      After correcting a Russian text and fixing its translation, record the
      corrected Russian's sha1 in the translation file.
"""

from __future__ import annotations

import argparse
import collections
import gzip
import hashlib
import json
import re
import sqlite3
import sys
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[2]
TOOL = Path(__file__).resolve().parent
DB_GZ = ROOT / 'assets' / 'db' / 'calendar.db.gz'
CONTENT = ROOT / 'content' / 'l10n'
DEFAULT_WORK = ROOT / 'research' / 'content-translation' / 'src'
CORRECTIONS = ROOT / 'content' / 'corrections'
REPLACEMENTS = ROOT / 'content' / 'replacements'

# Translatable tables: the id column, the translated text columns (title first,
# body last), and the column holding the Russian original's source line.
TABLES = {
    'description_holiday': {
        'title': 'name',
        'category': 'name_title',
        'body': 'holiday_description',
        'source': 'link_source',
    },
}

PROVENANCE = ['src_name', 'src_url', 'src_license', 'src_license_url', 'src_note']

CYRILLIC = re.compile(r'[\u0400-\u04FF]')
TAG = re.compile(r'<\s*(/?)\s*([a-zA-Z][a-zA-Z0-9]*)')
CAL_LINK = re.compile(
    r'<a[^>]*href="activity-run://DescriptionHolyActivityHost\?id=(\d+)"[^>]*>(.*?)</a>',
    re.S | re.I)
CAL_COLUMNS = ['great_holiday', 'big_holiday', 'holiday', 'icon_holiday']


# ---------------------------------------------------------------------------
# database
# ---------------------------------------------------------------------------

def open_db(path: Path = DB_GZ, corrections: bool = True) -> sqlite3.Connection:
    """The bundled database, inflated into memory (the gzip is never touched),
    with the validated corrections to the Russian applied (see apply_corrections),
    so every command sees the corrected original."""
    con = sqlite3.connect(':memory:')
    con.deserialize(gzip.decompress(path.read_bytes()))
    if corrections:
        errors, _ = apply_corrections(con)
        if errors:
            for e in errors:
                print(f'ERROR corrections: {e}', file=sys.stderr)
            raise SystemExit(1)
    return con


CORRECTIONS_TABLE = (
    'CREATE TABLE content_corrections (tbl TEXT NOT NULL, _id INTEGER NOT NULL, '
    'lang TEXT NOT NULL, note TEXT NOT NULL, PRIMARY KEY (tbl, _id, lang)) WITHOUT ROWID')


SOURCES_TABLE = (
    'CREATE TABLE content_sources (tbl TEXT NOT NULL, _id INTEGER NOT NULL, lang TEXT NOT NULL, '
    'src_name TEXT, src_url TEXT, src_license TEXT, src_license_url TEXT, src_note TEXT, '
    'body_sha1 TEXT, ai_translation TEXT, PRIMARY KEY (tbl, _id, lang)) WITHOUT ROWID')


def load_replacements(table: str) -> list[dict]:
    path = REPLACEMENTS / f'{table}.json'
    return json.loads(path.read_text(encoding='utf-8')) if path.exists() else []


def replacement(table: str, i: int) -> dict | None:
    return next((r for r in load_replacements(table) if r.get('id') == i), None)


def apply_replacements(con: sqlite3.Connection) -> tuple[list[str], bool]:
    """Apply content/replacements/<table>.json: an entry may carry its Russian text
    from another church source (e.g. the Pravoslavie.Ru calendar) instead of the
    upstream one, with that source's own credit. The new text lives in a file next to the
    JSON; the row's text and source line are set from it, and the content_sources
    table (the Russian credit shown in the reader's info panel) is rebuilt.
    Idempotent. Returns (errors, whether anything changed)."""
    errors: list[str] = []
    changed = False
    rows = []
    exists = con.execute("SELECT 1 FROM sqlite_master WHERE name = 'content_sources'").fetchone()
    cols = [c[1] for c in con.execute('PRAGMA table_info(content_sources)')] if exists else []
    applied = ({(t, i): h for t, i, h in con.execute('SELECT tbl, _id, body_sha1 FROM content_sources')}
               if 'body_sha1' in cols else {})
    for table, spec in TABLES.items():
        for k, r in enumerate(load_replacements(table)):
            where = f'{table} replacement #{k + 1} (id {r.get("id")})'
            src = r.get('source') or {}
            missing = [f for f in ('id', 'body_file', 'source', 'notes') if not r.get(f)]
            missing += [f'source.{f}' for f in ('name', 'url', 'license', 'license_url') if not src.get(f)]
            if missing:
                errors.append(f'{where}: lacks {", ".join(missing)}')
                continue
            path = REPLACEMENTS / r['body_file']
            if not path.exists():
                errors.append(f'{where}: no file {path.relative_to(ROOT)}')
                continue
            body = path.read_text(encoding='utf-8').replace('\r\n', '\n').strip('\n')
            body = body.replace('\n', '\r\n') + '\r\n\r\n'
            line = f'Источник: {src["url"]}'
            old = con.execute(f'SELECT {spec["body"]}, {spec["source"]} FROM {table} WHERE _id = ?',
                              (r['id'],)).fetchone()
            if old is None:
                errors.append(f'{where}: no such row')
                continue
            # The text is set once from the file (and again only when the file changes),
            # so the corrections applied after it on later runs are not undone.
            sha = hashlib.sha1(body.encode('utf-8')).hexdigest()
            if old[1] != line or applied.get((table, r['id'])) != sha:
                con.execute(f'UPDATE {table} SET {spec["body"]} = ?, {spec["source"]} = ? WHERE _id = ?',
                            (body, line, r['id']))
                changed = True
            rows.append((table, r['id'], 'ru', src['name'], src['url'], src['license'],
                         src['license_url'], r['notes'].get('ru', ''), sha,
                         # 'y' when the Russian text is our translation of the source.
                         src.get('ai_translation', 'n')))
    rows.sort()
    old_rows = sorted(con.execute('SELECT * FROM content_sources').fetchall()) if exists else None
    if old_rows != rows:
        con.execute('DROP TABLE IF EXISTS content_sources')
        con.execute(SOURCES_TABLE)
        con.executemany('INSERT INTO content_sources VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', rows)
        changed = True
    return errors, changed


def load_corrections(table: str) -> list[dict]:
    path = CORRECTIONS / f'{table}.json'
    return json.loads(path.read_text(encoding='utf-8')) if path.exists() else []


def apply_corrections(con: sqlite3.Connection) -> tuple[list[str], bool]:
    """Apply content/corrections/<table>.json to the Russian rows and rebuild the
    content_corrections table (the per-language notes shown in the reader's info
    panel). A correction is a validated fix of a plain mistake in the Russian
    source (a misspelled name, a wrong year); each carries its sources. Applying is
    idempotent: a correction whose `find` is gone and whose `replace` is present is
    already in. Returns (errors, whether anything changed)."""
    errors, changed = apply_replacements(con)
    notes: dict[tuple, list[str]] = collections.defaultdict(list)
    for table, spec in TABLES.items():
        for k, c in enumerate(load_corrections(table)):
            where = f'{table} correction #{k + 1} (id {c.get("id")})'
            if c.get('note_only'):
                # A disputed passage that no minimal fix can repair: the text stays as
                # written and the reader gets a note. The anchor must still be there.
                missing = [f for f in ('id', 'anchor', 'notes', 'sources') if not c.get(f)]
                if missing:
                    errors.append(f'{where}: a note-only correction lacks {", ".join(missing)}')
                    continue
                row = con.execute(f'SELECT {spec["body"]} FROM {table} WHERE _id = ?', (c['id'],)).fetchone()
                anchor = c['anchor']
                if row and '\r\n' in (row[0] or ''):
                    anchor = anchor.replace('\n', '\r\n')
                if row is None or anchor not in (row[0] or ''):
                    errors.append(f'{where}: the anchor of a note-only correction is not in the text')
                    continue
                for lang, note in c['notes'].items():
                    gpath = TOOL / f'glossary_{lang}.json'
                    no_cyr = json.loads(gpath.read_text(encoding='utf-8')).get('no_cyrillic', True) \
                        if gpath.exists() else lang != 'ru'
                    if no_cyr and CYRILLIC.search(note):
                        errors.append(f'{where}: the {lang} note contains Cyrillic')
                    notes[(table, c['id'], lang)].append(note)
                continue
            missing = [f for f in ('id', 'find', 'notes', 'sources') if not c.get(f)]
            if 'replace' not in c:
                missing.append('replace')
            if missing:
                errors.append(f'{where}: lacks {", ".join(missing)}')
                continue
            col = c.get('field', spec['body'])
            if col not in (spec['title'], spec['body']):
                errors.append(f'{where}: "field" must be {spec["title"]!r} or {spec["body"]!r}, not {col!r}')
                continue
            row = con.execute(f'SELECT {col} FROM {table} WHERE _id = ?', (c['id'],)).fetchone()
            if row is None:
                errors.append(f'{where}: no such row')
                continue
            text, n = row[0] or '', int(c.get('count', 1))
            # The corrections are written with \n; the Russian rows use \r\n.
            find, repl, anchor = c['find'], c['replace'], c.get('anchor', '')
            if '\r\n' in text:
                find, repl, anchor = (x.replace('\n', '\r\n') for x in (find, repl, anchor))
            if find in repl:
                errors.append(f'{where}: "find" is contained in "replace"; widen "find" so the fix '
                              'removes it (or a rebuild would apply it again)')
                continue
            found = text.count(find)
            if not repl and not c.get('anchor'):
                errors.append(f'{where}: a deletion needs an "anchor" (text next to the deleted span) '
                              'so a changed source is told apart from an applied fix')
                continue
            if found == n:
                con.execute(f'UPDATE {table} SET {col} = ? WHERE _id = ?',
                            (text.replace(find, repl), c['id']))
                changed = True
            elif not (found == 0 and (repl in text if repl else anchor in text)):
                errors.append(f'{where}: "find" occurs {found}x (expected {n}) and the fix is not in')
                continue
            for lang, note in c['notes'].items():
                gpath = TOOL / f'glossary_{lang}.json'
                no_cyr = json.loads(gpath.read_text(encoding='utf-8')).get('no_cyrillic', True) \
                    if gpath.exists() else lang != 'ru'
                if no_cyr and CYRILLIC.search(note):
                    errors.append(f'{where}: the {lang} note contains Cyrillic')
                notes[(table, c['id'], lang)].append(note)
    old = con.execute("SELECT 1 FROM sqlite_master WHERE name = 'content_corrections'").fetchone()
    def joined(v: list[str]) -> str:
        # One sentence per distinct note; a note repeated for several fixes in
        # the same entry (e.g. several typos) is shown once with its count.
        counts = collections.Counter(v)
        out = []
        for note in dict.fromkeys(v):
            k = counts[note]
            out.append(note if k == 1 else note.rstrip('.') + f' (×{k}).')
        return ' '.join(out)

    new_rows = sorted((t, i, l, joined(v)) for (t, i, l), v in notes.items())
    old_rows = sorted(con.execute('SELECT * FROM content_corrections').fetchall()) if old else None
    if old_rows != new_rows:
        con.execute('DROP TABLE IF EXISTS content_corrections')
        con.execute(CORRECTIONS_TABLE)
        con.executemany('INSERT INTO content_corrections VALUES (?, ?, ?, ?)', new_rows)
        changed = True
    return errors, changed


def write_db(con: sqlite3.Connection, path: Path = DB_GZ) -> None:
    con.commit()
    con.execute('VACUUM')
    data = con.serialize()
    path.write_bytes(gzip.compress(data, compresslevel=9, mtime=0))


def ru_sha1(text: str | None) -> str:
    return hashlib.sha1((text or '').encode('utf-8')).hexdigest()


def strip_tags(s: str) -> str:
    return re.sub(r'<[^>]+>', '', s or '').strip()


def calendar_lines(con: sqlite3.Connection, lang: str) -> dict[int, dict]:
    """For every description id the calendar links, the (first) day and the line
    of the [lang] calendar cell naming it — the established name of the entry."""
    out: dict[int, dict] = {}
    cols = ', '.join(f'{lang}_{c}' for c in CAL_COLUMNS)
    for month, day, *cells in con.execute(
            f'SELECT month, day, {cols} FROM data_calendar ORDER BY month, day'):
        for cell in cells:
            for line in (cell or '').replace('\r', '').split('\n'):
                for m in CAL_LINK.finditer(line):
                    i = int(m.group(1))
                    if i not in out:
                        out[i] = {'month': month, 'day': day,
                                  'link': strip_tags(m.group(2)),
                                  'line': strip_tags(line).strip('• ').strip()}
    return out


def russian_month_ids(con: sqlite3.Connection, month: int) -> list[int]:
    ids: list[int] = []
    cols = ', '.join(f'ru_{c}' for c in CAL_COLUMNS)
    for (cells) in con.execute(
            f'SELECT {cols} FROM data_calendar WHERE month = ? ORDER BY day', (month,)):
        for cell in cells:
            for m in CAL_LINK.finditer(cell or ''):
                i = int(m.group(1))
                if i not in ids:
                    ids.append(i)
    return ids


# ---------------------------------------------------------------------------
# translation files
# ---------------------------------------------------------------------------

def normalize(text: str) -> str:
    return (text or '').replace('\r\n', '\n').replace('\r', '\n')


def paragraphs(text: str) -> list[str]:
    body = normalize(text).strip()
    return [p for p in re.split(r'\n[ \t\u00a0]*\n+', body) if p.strip()] if body else []


def lines(text: str) -> list[str]:
    return [l for l in normalize(text).split('\n') if l.strip()]


def tag_counts(text: str) -> collections.Counter:
    return collections.Counter(
        (m.group(1) + m.group(2).lower()) for m in TAG.finditer(text or ''))


def parse_file(path: Path) -> tuple[dict[str, str], str]:
    raw = normalize(path.read_text(encoding='utf-8'))
    head, sep, body = raw.partition('\n---\n')
    if not sep:
        raise ValueError('no "---" line between the header and the body')
    meta: dict[str, str] = {}
    for line in head.split('\n'):
        if not line.strip():
            continue
        key, colon, value = line.partition(':')
        if not colon:
            raise ValueError(f'bad header line: {line!r}')
        meta[key.strip()] = value.strip()
    return meta, body.strip('\n')


def translation_files(table: str, lang: str | None = None):
    base = CONTENT / table
    if not base.is_dir():
        return
    for lang_dir in sorted(p for p in base.iterdir() if p.is_dir()):
        if lang and lang_dir.name != lang:
            continue
        for f in sorted(lang_dir.glob('*.txt'), key=lambda p: (len(p.stem), p.stem)):
            yield lang_dir.name, f


def load_json(name: str) -> dict:
    return json.loads((TOOL / name).read_text(encoding='utf-8'))


# ---------------------------------------------------------------------------
# commands
# ---------------------------------------------------------------------------

def cmd_prepare(args) -> int:
    spec = TABLES[args.table]
    con = open_db()
    cal = calendar_lines(con, args.lang)
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    manifest = []
    done = {int(f.stem) for _, f in translation_files(args.table, args.lang) if f.stem.isdigit()}
    seen: set[int] = set()
    ids = []
    exclude = {int(x) for x in (args.exclude or '').split(',') if x.strip()}
    if args.rest:
        candidates = [r[0] for r in con.execute(
            f'SELECT _id FROM {args.table} WHERE TRIM(COALESCE({spec["body"]}, \'\')) != \'\' ORDER BY _id')]
    else:
        candidates = [i for month in args.month for i in russian_month_ids(con, month)]
    for i in candidates:
        if i not in done and i not in seen and i not in exclude:
            seen.add(i)
            ids.append(i)
    for i in ids:
        row = con.execute(
            f'SELECT {spec["title"]}, {spec["category"]}, {spec["body"]}, {spec["source"]} '
            f'FROM {args.table} WHERE _id = ?', (i,)).fetchone()
        if row is None:
            print(f'warning: id {i} is linked but has no {args.table} row', file=sys.stderr)
            continue
        title, category, body, source = row
        c = cal.get(i, {})
        header = [
            f'id: {i}',
            f'calendar_day: {c.get("month", "")}-{c.get("day", "")}',
            f'calendar_link_{args.lang}: {c.get("link", "")}',
            f'calendar_line_{args.lang}: {c.get("line", "")}',
            f'ru_name: {title}',
            f'ru_name_title: {category}',
            f'ru_source: {source}',
            f'ru_sha1: {ru_sha1(body)}',
            f'ru_paragraphs: {len(paragraphs(body))}',
        ]
        (out / f'{i}.txt').write_text('\n'.join(header) + '\n---\n' + normalize(body).strip('\n') + '\n',
                                      encoding='utf-8')
        manifest.append({'id': i, 'day': c.get('day'), 'chars': len(body or ''),
                         'category': category})
    name = 'manifest-rest.json' if args.rest else 'manifest-m' + '-'.join(str(m) for m in args.month) + '.json'
    (out / name).write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding='utf-8')
    print(f'{len(manifest)} work files in {out}')
    return 0


def cmd_verse(args) -> int:
    con = open_db()
    want = args.book.strip().lower()
    books = con.execute('SELECT _id, name_book FROM bible_bk').fetchall()
    match = [b for b in books if b[1].lower() == want] or \
        [b for b in books if b[1].lower().startswith(want)]
    if not match:
        print('no such book; books are: ' + ', '.join(b[1] for b in books))
        return 1
    book_id, book_name = match[0]
    m = re.fullmatch(r'(\d+)(?::(\d+)(?:[-–](\d+))?)?', args.ref.strip())
    if not m:
        print('reference is CH or CH:V or CH:V-V')
        return 1
    ch, v1, v2 = int(m.group(1)), m.group(2), m.group(3)
    row = con.execute('SELECT chapter_text FROM bible_book_bk WHERE id_bible = ? AND chapter_id = ?',
                      (book_id, ch)).fetchone()
    if row is None:
        print(f'{book_name} has no chapter {ch}')
        return 1
    lo = int(v1) if v1 else 1
    hi = int(v2) if v2 else (lo if v1 else 10 ** 6)
    for para in row[0].split('<p>'):
        t = strip_tags(para).replace('\u00a0', ' ').strip()
        vm = re.match(r'(\d+)\s+(.*)', t, re.S)
        if vm and lo <= int(vm.group(1)) <= hi:
            print(f'{book_name} {ch}:{vm.group(1)} {vm.group(2)}')
    return 0


def strip_len(s: str) -> int:
    return len(re.sub(r'\s+', ' ', strip_tags(s)).strip())


def tag_seq(s: str) -> list[str]:
    return [(m.group(1) + m.group(2).lower()) for m in TAG.finditer(s or '')]


NUMBER = re.compile(r'(?<![\d.])\d{3,}(?![\d])')


def check_file(con, table: str, lang: str, path: Path, cal: dict, glossary: dict,
               allow_stale: bool = False) -> tuple[list, list]:
    spec = TABLES[table]
    errors: list[str] = []
    warnings: list[str] = []
    try:
        meta, body = parse_file(path)
    except (ValueError, UnicodeDecodeError) as e:
        return [str(e)], []
    if not path.stem.isdigit():
        return ['the file name must be the entry id'], []
    i = int(path.stem)
    row = con.execute(f'SELECT {spec["body"]} FROM {table} WHERE _id = ?', (i,)).fetchone()
    if row is None:
        return [f'id {i} is not in {table}'], []
    ru = row[0] or ''
    name = meta.get('name', '')
    if not name:
        errors.append('header has no name')
    if not meta.get('ru_sha1'):
        errors.append('header has no ru_sha1')
    elif meta['ru_sha1'] != ru_sha1(ru):
        msg = 'stale: the Russian text changed since this was translated'
        (warnings if allow_stale else errors).append(msg)
    first = body.split('\n', 1)[0].strip()
    if first != f'<b>{name}</b>':
        errors.append(f'the body must start with <b>{name}</b>; it starts {first[:80]!r}')
    p_ru, p_tr = paragraphs(ru), paragraphs(body)
    if len(p_ru) != len(p_tr):
        errors.append(f'{len(p_tr)} paragraphs, the Russian has {len(p_ru)}')
    else:
        l_ru, l_tr = len(lines(ru)), len(lines(body))
        if l_ru != l_tr:
            errors.append(f'{l_tr} non-empty lines, the Russian has {l_ru} (keep its line breaks)')
        # Paragraph by paragraph: a moved break or a dropped passage shows as a
        # paragraph far shorter or longer than its Russian. On the September set
        # every real paragraph of 80+ characters lies within 0.84–1.54 of the
        # Russian, and none below 0.73 of its entry's median; the bounds keep a
        # margin on both. Order and very short paragraphs are left to review.
        ratios = {k: strip_len(b) / strip_len(a) for k, (a, b) in enumerate(zip(p_ru, p_tr), 1)
                  if strip_len(a) >= 80}
        median = sorted(ratios.values())[len(ratios) // 2] if ratios else 1.0
        for k, (a, b) in enumerate(zip(p_ru, p_tr), 1):
            if tag_seq(a) != tag_seq(b):
                errors.append(f'paragraph {k}: tags {tag_seq(b)} differ from the Russian {tag_seq(a)}')
            r = ratios.get(k)
            if r is not None and not (0.75 <= r <= 1.7 and r >= 0.65 * median):
                errors.append(f'paragraph {k}: {r:.2f} of the Russian length (entry median '
                              f'{median:.2f}) — something is missing or moved')
            b_digits = re.sub(r'(?<=\d)[,\u00a0 ](?=\d{3}\b)', '', b)  # 9,000 = 9000
            missing = [n for n in NUMBER.findall(re.sub(r'(?<=\d)[\u00a0 ](?=\d{3}\b)', '', strip_tags(a)))
                       if n not in b_digits]
            if missing and not re.search(r'(?i)hundred|thousand', b):
                warnings.append(f'paragraph {k}: number(s) {", ".join(missing)} not in the translation')
    if glossary.get('no_cyrillic', True):
        hits = CYRILLIC.findall(name + body)
        if hits:
            errors.append(f'{len(hits)} Cyrillic letters left, e.g. {"".join(hits[:12])!r}')
    text = name + '\n' + body
    # A text published as is by its source (an entry's credits say ai_translation "n")
    # keeps the source's own wording: the house glossary applies to our title only.
    if ((replacement(table, i) or {}).get('credits', {}).get(lang, {})).get('ai_translation') == 'n':
        text = name
    for rule in glossary.get('forbidden', []):
        for m in re.finditer(rule['pattern'], text):
            errors.append(f'forbidden {m.group(0)!r}: {rule["use"]}')
    for rule in glossary.get('warn', []):
        for m in re.finditer(rule['pattern'], text):
            warnings.append(f'check {m.group(0)!r}: {rule["use"]}')
    link = cal.get(i, {}).get('link')

    def plain(s: str) -> str:  # quote style is not a naming difference
        return re.sub(r"[\"'“”‘’«»]", '', s).lower().removeprefix('the ')

    if link and plain(link) not in plain(name):
        warnings.append(f'the calendar names this entry {link!r}; the title is {name!r}')
    return errors, warnings


def language_errors(con, table: str, lang: str, ids: list[int]) -> list[str]:
    """What a language needs besides its files: a credit for the table, and a
    category name for every category its entries use (else the Russian one
    would be shown in the translated list)."""
    spec = TABLES[table]
    errors = []
    credit = load_json('credits.json').get(lang, {}).get(table)
    if credit is None:
        errors.append(f'credits.json has no "{lang}" → "{table}" entry')
    else:
        for c in PROVENANCE:
            if c not in credit:
                errors.append(f'credits.json "{lang}" → "{table}" lacks "{c}"')
                continue
            try:
                credit[c].format(site='example.org', url='https://example.org/x')
            except (KeyError, IndexError, ValueError) as e:
                errors.append(f'credits.json "{lang}" → "{table}" → "{c}": bad template ({e!r}); '
                              'only {site} and {url} may be used')
    cats = load_json('categories.json').get(lang, {})
    used = {r[0] or '' for i in ids for r in con.execute(
        f'SELECT {spec["category"]} FROM {table} WHERE _id = ?', (i,))}
    for c in sorted(used - set(cats)):
        errors.append(f'categories.json "{lang}" has no name for the category {c!r}')
    return errors


def validate(con, table: str, lang_filter: str | None = None, only: set | None = None,
             allow_stale: bool = False, quiet: bool = False) -> tuple[int, int, int]:
    """Run every check; print findings. Returns (files, files with errors, warnings)."""
    total = bad = n_warn = 0
    cals: dict[str, dict] = {}
    by_lang: dict[str, list[int]] = collections.defaultdict(list)
    cols = [r[1] for r in con.execute('PRAGMA table_info(data_calendar)')]
    for lang, f in translation_files(table, lang_filter):
        if only is not None and f.stem not in only:
            continue
        if lang not in cals:
            cals[lang] = calendar_lines(con, lang) if f'{lang}_holiday' in cols else {}
        glossary_path = TOOL / f'glossary_{lang}.json'
        glossary = load_json(glossary_path.name) if glossary_path.exists() else {}
        errors, warnings = check_file(con, table, lang, f, cals[lang], glossary, allow_stale)
        if f.stem.isdigit():
            by_lang[lang].append(int(f.stem))
        total += 1
        bad += bool(errors)
        n_warn += len(warnings)
        for e in errors:
            print(f'ERROR {table}/{lang}/{f.name}: {e}')
        if not quiet:
            for w in warnings:
                print(f'warn  {table}/{lang}/{f.name}: {w}')
    lang_bad = 0
    for lang, ids in by_lang.items():
        for e in language_errors(con, table, lang, ids):
            print(f'ERROR {table}/{lang}: {e}')
            lang_bad += 1
    return total, bad, n_warn, lang_bad


def cmd_check(args) -> int:
    con = open_db()
    # Idempotency: a second application of the corrections must change nothing
    # (each rebuild starts from a gz that already holds them).
    again_errors, again_changed = apply_corrections(con)
    if again_errors or again_changed:
        for e in again_errors:
            print(f'ERROR corrections (second pass): {e}')
        print('ERROR corrections: applying them twice changes the text; widen the "find" strings')
        return 1
    only = {x.strip() for x in args.ids.split(',')} if args.ids else None
    total = bad = n_warn = lang_bad = 0
    for table in ([args.table] if args.table else TABLES):
        t, b, w, lb = validate(con, table, args.lang, only, args.allow_stale, args.quiet)
        total, bad, n_warn, lang_bad = total + t, bad + b, n_warn + w, lang_bad + lb
    print(f'{total} files checked, {bad} with errors, {n_warn} warnings'
          + (f', {lang_bad} language errors' if lang_bad else ''))
    return 1 if bad or lang_bad else 0


STALE_NOTE = (' The Russian text has been revised since this translation was made; '
              'the translation will be brought up to date.')


def cmd_build(args) -> int:
    con = sqlite3.connect(':memory:')
    con.deserialize(gzip.decompress(DB_GZ.read_bytes()))
    corr_errors, corr_changed = apply_corrections(con)
    again_errors, again_changed = apply_corrections(con)
    if again_changed:
        corr_errors.append('applying the corrections twice changes the text; widen the "find" strings')
    for e in corr_errors:
        print(f'ERROR corrections: {e}')
    if corr_errors:
        print('nothing written. Fix the corrections, then build again.')
        return 1
    only = None
    if args.only:
        only = set()
        for part in args.only.split(','):
            part = part.strip()
            if part.endswith('.json'):
                only |= {str(x) for x in json.loads(Path(part).read_text(encoding='utf-8'))}
            elif part:
                only.add(part)
    bad = 0
    for table in TABLES:
        _, b, _, lb = validate(con, table, only=only, allow_stale=args.allow_stale, quiet=True)
        bad += b + lb
    if bad:
        print(f'{bad} problem(s): nothing written. Fix them (see check), then build again.')
        return 1
    categories = load_json('categories.json')
    credits = load_json('credits.json')
    changed = corr_changed
    for table, spec in TABLES.items():
        l10n = f'{table}_l10n'
        create = (
            f'CREATE TABLE {l10n} ('
            f'_id INTEGER NOT NULL, lang TEXT NOT NULL, '
            f'{spec["title"]} TEXT, {spec["category"]} TEXT, {spec["body"]} TEXT, '
            + ''.join(f'{c} TEXT, ' for c in PROVENANCE)
            + 'ru_sha1 TEXT, ai_translation TEXT, PRIMARY KEY (_id, lang)) WITHOUT ROWID')
        rows = []
        for lang, f in translation_files(table):
            if only is not None and f.stem not in only:
                continue
            meta, body = parse_file(f)
            i = int(f.stem)
            category, ru_body, source = con.execute(
                f'SELECT {spec["category"]}, {spec["body"]}, {spec["source"]} FROM {table} WHERE _id = ?',
                (i,)).fetchone()
            url_m = re.search(r'https?://\S+', source or '')
            url = url_m.group(0) if url_m else ''
            site = urlparse(url).netloc.removeprefix('www.') if url else ''
            credit = credits[lang][table]
            fill = {'site': site or credit.get('unknown_site', ''), 'url': url}
            # A replaced Russian text (content/replacements) has its own credit terms.
            repl = replacement(table, i)
            credit = {**credit, **((repl or {}).get('credits', {}).get(lang, {}))}
            # The source link is the Russian row's, unless the entry's credits name the
            # page the translation's own text comes from (e.g. a source's English version).
            own_url = ((repl or {}).get('credits', {}).get(lang, {})).get('src_url')
            prov = {c: ((own_url or url) if c == 'src_url' else credit[c].format(**fill))
                    for c in PROVENANCE}
            if meta['ru_sha1'] != ru_sha1(ru_body):
                prov['src_note'] += STALE_NOTE
            # ai_translation: 'y' for a text we translated (every translation file, unless
            # its entry's credits say the text is published as is, e.g. OrthodoxWiki's own
            # English); the reader may later be told so.
            ai = credit.get('ai_translation', 'y')
            rows.append((i, lang, meta['name'], categories[lang][category or ''],
                         body.replace('\n', '\r\n'), *(prov[c] for c in PROVENANCE), meta['ru_sha1'], ai))
        rows.sort(key=lambda r: (r[0], r[1]))
        old_sql = con.execute("SELECT sql FROM sqlite_master WHERE type = 'table' AND name = ?",
                              (l10n,)).fetchone()
        old_rows = (con.execute(f'SELECT * FROM {l10n} ORDER BY _id, lang').fetchall()
                    if old_sql else None)
        extra_idx = con.execute("SELECT name FROM sqlite_master WHERE type = 'index' AND "
                                "tbl_name = ? AND sql IS NOT NULL", (l10n,)).fetchall()
        if old_sql and old_sql[0] == create and old_rows == rows and not extra_idx:
            print(f'{l10n}: {len(rows)} rows, unchanged')
            continue
        changed = True
        con.execute(f'DROP TABLE IF EXISTS {l10n}')
        con.execute(create)
        if rows:
            con.executemany(f'INSERT INTO {l10n} VALUES ({", ".join("?" * len(rows[0]))})', rows)
        print(f'{l10n}: {len(rows)} rows')
    if not changed:
        print('nothing changed; calendar.db.gz left as it is')
        return 0
    write_db(con)
    print(f'wrote {DB_GZ.relative_to(ROOT)} ({DB_GZ.stat().st_size:,} bytes). '
          f'Bump AppDatabase._dbVersion.')
    return 0


def cmd_rehash(args) -> int:
    """After a correction to the Russian, and the matching fix in a translation,
    record the corrected Russian's sha1 in that translation file."""
    con = open_db()
    spec = TABLES[args.table]
    for i in [x.strip() for x in args.ids.split(',') if x.strip()]:
        f = CONTENT / args.table / args.lang / f'{i}.txt'
        raw = f.read_text(encoding='utf-8')
        body = con.execute(f'SELECT {spec["body"]} FROM {args.table} WHERE _id = ?', (int(i),)).fetchone()[0]
        new = re.sub(r'(?m)^ru_sha1: .*$', f'ru_sha1: {ru_sha1(body)}', raw, count=1)
        f.write_text(new, encoding='utf-8', newline='\n')
        print(f'{f.name}: {"updated" if new != raw else "already current"}')
    return 0


def main(argv=None) -> int:
    sys.stdout.reconfigure(encoding='utf-8')
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest='cmd', required=True)
    pr = sub.add_parser('prepare')
    pr.add_argument('--table', default='description_holiday', choices=TABLES)
    pr.add_argument('--lang', default='en')
    which = pr.add_mutually_exclusive_group(required=True)
    which.add_argument('--month', type=int, action='append',
                       help='a calendar month (repeatable); entries already translated, or linked from an '
                            'earlier month given, are skipped')
    which.add_argument('--rest', action='store_true',
                       help='every entry with a text that is not translated yet, whatever links to it')
    pr.add_argument('--exclude', help='comma-separated ids to leave out (e.g. entries handled separately)')
    pr.add_argument('--out', default=str(DEFAULT_WORK))
    v = sub.add_parser('verse')
    v.add_argument('book')
    v.add_argument('ref')
    ch = sub.add_parser('check')
    ch.add_argument('--lang')
    ch.add_argument('--table', choices=TABLES)
    ch.add_argument('--quiet', action='store_true', help='errors only')
    ch.add_argument('--ids', help='comma-separated entry ids to check (default: all)')
    ch.add_argument('--allow-stale', action='store_true',
                    help='report a translation of an outdated Russian text as a warning')
    b = sub.add_parser('build')
    b.add_argument('--allow-stale', action='store_true',
                   help='ship translations of an outdated Russian text, with a note in their credit')
    b.add_argument('--only', help='build only these entries: ids and/or JSON id lists, comma-separated '
                                  '(e.g. a release that excludes work in progress)')
    rh = sub.add_parser('rehash')
    rh.add_argument('--table', default='description_holiday', choices=TABLES)
    rh.add_argument('--lang', default='en')
    rh.add_argument('--ids', required=True)
    args = p.parse_args(argv)
    return {'prepare': cmd_prepare, 'verse': cmd_verse, 'check': cmd_check,
            'build': cmd_build, 'rehash': cmd_rehash}[args.cmd](args)


if __name__ == '__main__':
    sys.exit(main())
