"""Build the English "Brenton / KJV" Bible tables from eBible.org USFM.

    python -I tool/import_bible_brenton_kjv.py <brenton_usfm_dir> <kjv_usfm_dir> <calendar.db>

Sources (both public domain, from eBible.org):
  * eng-Brenton  — Sir Lancelot C. L. Brenton, The Septuagint Version of the Old
    Testament (London: Samuel Bagster & Sons, 1844; with the Apocrypha, 1851).
  * eng-kjv      — the King James Version (1611; the 1769 standard text) with
    the Apocrypha. Only its New Testament and its 2 Esdras are used.

Writes two tables into <calendar.db>, replacing them if present:
  bible_bk       (_id, name_book, azbyka_link)            — one row per book
  bible_book_bk  (_id, id_bible, chapter_name, chapter_id, chapter_text)

The layout mirrors the WEB tables (bible_en / bible_book_en) exactly: the same
book ids as the Russian Synodal Bible (so the reader's translation switch maps
book for book), the same English book names, verses as "<p>N\u00a0text\r\n".

Brenton's 1851 Apocrypha (Tobit, Judith, Wisdom, Sirach, Baruch, 1-2 Maccabees,
1 Esdras, Susanna, Bel) is itself the KJV's text, so the UK Crown caveat
covers those books too.

Arrangement onto the Synodal books and chapters (disclosed in the app's info
panel, bibleSource('brenton_kjv')):
  * Old Testament from Brenton, in the Septuagint's own text; Joel and Malachi
    re-divided (Joel 3 -> 2:28-32, Joel 4 -> 3; Malachi 3:19-24 -> 4:1-6, by
    content because the Septuagint places "Remember the law of Moses" last).
  * Plain chapter-break shifts re-divided by BOUNDARY_SHIFTS (size derived
    from the Synodal verse counts, applied only when both sides agree;
    NOT_A_SHIFT lists the look-alikes that already line up); 3 Kingdoms 20/21
    reordered (CHAPTER_ORDER); Isaiah 63:19/64 and Nehemiah 3/4 mapped by
    content; Romans 16:25-27 -> 14:24-26; Sirach's prologue labelled
    "Prologue 1-8"; KJV heading paragraphs (epistle subscriptions) dropped.
  * Proverbs 30 and 31:1-9, which the Septuagint carries inside chapter 24
    (24:22f-t, 24:35-53, 24:54-62), are put back at their Synodal places, by
    content; the Septuagint-only sayings 24:22a-e stay in chapter 24.
  * Brenton's Esdras B is split into Ezra (1-10) and Nehemiah (11-23 -> 1-13).
  * Susanna and Bel become Daniel 13 and 14, as in the Synodal.
  * 2 Esdras (Synodal "3 Ezra"), which the Septuagint lacks, comes from the KJV
    Apocrypha. New Testament from the KJV, in the Slavonic book order.
  * The Prayer of Manasseh and 4 Maccabees (Brenton) take ids 78 and 79, after
    Revelation; the app lists them after 2 Chronicles and 3 Maccabees.
Translator-supplied words (USFM \\add, italics in print) are kept as <i>;
footnotes, cross references and alternate verse numbers are dropped.
"""
import glob
import os
import re
import sqlite3
import sys

# Synodal book id -> (source, USFM code, English name). Names are the WEB's.
BOOKS = {
    1: ('B', 'GEN', 'Genesis'), 2: ('B', 'EXO', 'Exodus'), 3: ('B', 'LEV', 'Leviticus'),
    4: ('B', 'NUM', 'Numbers'), 5: ('B', 'DEU', 'Deuteronomy'), 6: ('B', 'JOS', 'Joshua'),
    7: ('B', 'JDG', 'Judges'), 8: ('B', 'RUT', 'Ruth'), 9: ('B', '1SA', '1 Samuel'),
    10: ('B', '2SA', '2 Samuel'), 11: ('B', '1KI', '1 Kings'), 12: ('B', '2KI', '2 Kings'),
    13: ('B', '1CH', '1 Chronicles'), 14: ('B', '2CH', '2 Chronicles'),
    15: ('B', 'EZR', 'Ezra'), 16: ('B', 'EZR', 'Nehemiah'), 17: ('B', 'ESG', 'Esther'),
    18: ('B', 'JOB', 'Job'), 19: ('B', 'PSA', 'Psalms'), 20: ('B', 'PRO', 'Proverbs'),
    21: ('B', 'ECC', 'Ecclesiastes'), 22: ('B', 'SNG', 'Song of Solomon'),
    23: ('B', 'ISA', 'Isaiah'), 24: ('B', 'JER', 'Jeremiah'), 25: ('B', 'LAM', 'Lamentations'),
    26: ('B', 'EZK', 'Ezekiel'), 27: ('B', 'DAG', 'Daniel'), 28: ('B', 'HOS', 'Hosea'),
    29: ('B', 'JOL', 'Joel'), 30: ('B', 'AMO', 'Amos'), 31: ('B', 'OBA', 'Obadiah'),
    32: ('B', 'JON', 'Jonah'), 33: ('B', 'MIC', 'Micah'), 34: ('B', 'NAM', 'Nahum'),
    35: ('B', 'HAB', 'Habakkuk'), 36: ('B', 'ZEP', 'Zephaniah'), 37: ('B', 'HAG', 'Haggai'),
    38: ('B', 'ZEC', 'Zechariah'), 39: ('B', 'MAL', 'Malachi'), 40: ('B', '1ES', '1 Esdras'),
    41: ('B', 'TOB', 'Tobit'), 42: ('B', 'JDT', 'Judith'), 43: ('B', 'WIS', 'Wisdom of Solomon'),
    44: ('B', 'SIR', 'Sirach'), 45: ('B', 'LJE', 'Letter of Jeremiah'), 46: ('B', 'BAR', 'Baruch'),
    47: ('B', '1MA', '1 Maccabees'), 48: ('B', '2MA', '2 Maccabees'), 49: ('B', '3MA', '3 Maccabees'),
    50: ('K', '2ES', '2 Esdras'),
    51: ('K', 'MAT', 'Matthew'), 52: ('K', 'MRK', 'Mark'), 53: ('K', 'LUK', 'Luke'),
    54: ('K', 'JHN', 'John'), 55: ('K', 'ACT', 'Acts'), 56: ('K', 'JAS', 'James'),
    57: ('K', '1PE', '1 Peter'), 58: ('K', '2PE', '2 Peter'), 59: ('K', '1JN', '1 John'),
    60: ('K', '2JN', '2 John'), 61: ('K', '3JN', '3 John'), 62: ('K', 'JUD', 'Jude'),
    63: ('K', 'ROM', 'Romans'), 64: ('K', '1CO', '1 Corinthians'), 65: ('K', '2CO', '2 Corinthians'),
    66: ('K', 'GAL', 'Galatians'), 67: ('K', 'EPH', 'Ephesians'), 68: ('K', 'PHP', 'Philippians'),
    69: ('K', 'COL', 'Colossians'), 70: ('K', '1TH', '1 Thessalonians'),
    71: ('K', '2TH', '2 Thessalonians'), 72: ('K', '1TI', '1 Timothy'), 73: ('K', '2TI', '2 Timothy'),
    74: ('K', 'TIT', 'Titus'), 75: ('K', 'PHM', 'Philemon'), 76: ('K', 'HEB', 'Hebrews'),
    77: ('K', 'REV', 'Revelation'),
    78: ('B', 'MAN', 'Prayer of Manasseh'), 79: ('B', '4MA', '4 Maccabees'),
}


def read_usfm(folder):
    """{CODE: {chapter: [(verse_label, html), ...]}} for every USFM file."""
    books = {}
    for path in sorted(glob.glob(os.path.join(folder, '*.usfm'))):
        src = open(path, encoding='utf-8').read()
        m = re.search(r'^\\id (\S+)', src, re.M)
        if not m:
            continue
        code = m.group(1)
        # Heading paragraphs go with their text (e.g. the KJV epistles'
        # closing "Written to the Romans from Corinthus…"), so it is not glued
        # onto the last verse. \sc (small caps) is a span, not a heading.
        src = re.sub(r'\\(?:s\d*|ms\d*|mr|r|sp|cl)(?=\s)[^\n]*', '', src)
        chapters, ch, verses, label, buf = {}, None, None, None, []

        def flush():
            if label is not None and verses is not None:
                text = clean(' '.join(buf))
                if text:
                    verses.append((label, text))

        for tok in re.split(r'(\\c \d+|\\v \S+)', src):
            if tok.startswith('\\c '):
                flush()
                ch = int(tok[3:])
                verses = chapters.setdefault(ch, [])
                label, buf = None, []
            elif tok.startswith('\\v '):
                flush()
                label, buf = tok[3:], []
            elif label is not None:
                buf.append(tok)
        flush()
        books[code] = chapters
    return books


def clean(s):
    s = re.sub(r'\\f .*?\\f\*', ' ', s, flags=re.S)          # footnotes
    s = re.sub(r'\\x .*?\\x\*', ' ', s, flags=re.S)          # cross references
    s = re.sub(r'\\vp .*?\\vp\*', ' ', s, flags=re.S)        # alternate verse numbers
    s = re.sub(r'\\\+?w ([^|\\]*)(?:\|[^\\]*)?\\\+?w\*', r'\1', s)  # KJV word tags
    s = re.sub(r'\\\+?add\*?', lambda m: '</i>' if m.group(0).endswith('*') else '<i>', s)
    s = re.sub(r'\\\+?it\*?', lambda m: '</i>' if m.group(0).endswith('*') else '<i>', s)
    s = re.sub(r'\\\+?(?:nd|sc|wj|tl|qs)\*?', '', s)         # spans kept as plain text
    s = re.sub(r'\\[a-z]+\d*\*?', ' ', s)                    # paragraph/poetry markers
    s = s.replace('¶', ' ')
    s = re.sub(r'\s+', ' ', s)
    # Spaces belong outside the italics: "x<i> y </i>z" -> "x <i>y</i> z".
    s = re.sub(r'<i>\s+', ' <i>', s)
    s = re.sub(r'\s+</i>', '</i> ', s)
    s = re.sub(r'\s+', ' ', s).strip()
    s = re.sub(r'\s+([,.;:!?])', r'\1', s)
    s = s.replace('<i></i>', '').replace('</i> <i>', ' ')
    return s


def synodal_chapters(book_id, b, k):
    """The book's chapters as {chapter: [(label, html)]} in Synodal division."""
    src, code, _ = BOOKS[book_id]
    data = (b if src == 'B' else k)[code]
    if book_id == 15:
        return {c: data[c] for c in range(1, 11)}
    if book_id == 16:
        return {c - 10: data[c] for c in range(11, 24)}
    if book_id == 27:
        out = dict(data)
        out[13] = b['SUS'][1]
        out[14] = b['BEL'][1]
        return out
    if book_id == 20:   # Proverbs: LXX 24 carries MT 30 and 31:1-9
        v24 = dict(data[24])
        f_to_t = ['22f', '22g', '22h', '22i', '22k', '22l', '22m',
                  '22n', '22o', '22p', '22q', '22r', '22s', '22t']
        moved = set(f_to_t) | {str(n) for n in range(35, 63)}
        out = {c: data[c] for c in data if c not in (24, 30, 31)}
        out[24] = [(l, t) for l, t in data[24] if l not in moved]
        out[30] = ([(str(i + 1), v24[l]) for i, l in enumerate(f_to_t)] +
                   [(str(n - 20), v24[str(n)]) for n in range(35, 54)])
        out[31] = ([(str(n - 53), v24[str(n)]) for n in range(54, 63)] +
                   [(l, t) for l, t in data[31]])
        return out
    if book_id == 29:   # Joel: LXX/MT 3 -> 2:28-32, 4 -> 3
        out = {1: data[1], 2: list(data[2])}
        out[2] += [(str(27 + int(v)), t) for v, t in data[3]]
        out[3] = data[4]
        return out
    if book_id == 39:   # Malachi: 3:19-24 -> 4:1-6, by content
        v = dict(data[3])
        out = {1: data[1], 2: data[2]}
        out[3] = [(l, t) for l, t in data[3] if int(re.match(r'\d+', l).group()) <= 18]
        out[4] = [('1', v['19']), ('2', v['20']), ('3', v['21']),
                  ('4', v['24']), ('5', v['22']), ('6', v['23'])]
        return out
    return data


# Chapter breaks where the Septuagint/Hebrew division differs from the Synodal
# by a plain shift of verses across the boundary (book id -> chapters N whose
# boundary N/N+1 is re-divided). The size of each shift is NOT written here: it
# is derived from the Synodal's own verse counts, and a boundary is moved only
# when both sides agree (Synodal max(N) - ours(N) == ours(N+1) - Synodal
# max(N+1)), i.e. when it really is a pure shift; otherwise it is reported and
# left alone.
BOUNDARY_SHIFTS = {
    1: [31], 2: [7, 21], 3: [5], 4: [12, 16], 5: [12, 22], 6: [5], 9: [20],
    10: [18], 12: [11], 13: [5], 14: [1, 13], 16: [9], 18: [39], 23: [8],
    24: [8], 26: [20], 27: [3, 5], 28: [1, 11], 33: [4], 34: [1], 38: [1],
}

# Boundaries whose verse counts would fit a shift but whose verses already
# line up with the Synodal — moving them would break them (checked by content).
NOT_A_SHIFT = {(23, 2), (41, 6), (44, 16)}      # Isaiah 2/3, Tobit 6/7, Sirach 16/17

# Whole chapters the Septuagint orders differently: book id -> {Synodal chapter:
# our chapter}. Checked against the Synodal verse counts before use. (Sirach
# 30-36 is not a whole-chapter reorder and stays in the Septuagint order.)
CHAPTER_ORDER = {
    11: {20: 21, 21: 20},                                    # 3 Kingdoms
}


def _num(label):
    return int(re.match(r'\d+', label).group())


def _relabel(label, delta):
    m = re.match(r'(\d+)(.*)', label)
    return f'{int(m.group(1)) + delta}{m.group(2)}'


def _max(verses):
    return max((_num(l) for l, _ in verses if re.match(r'\d', l)), default=0)


def synodal_max(db, book_id):
    out = {}
    for ch, text in db.execute('SELECT chapter_id, chapter_text FROM bible_book '
                               'WHERE id_bible = ?', (book_id,)):
        nums = [int(n) for n in re.findall(r'<p>(\d+)', text or '')]
        out[ch] = max(nums, default=0)
    return out


def align(book_id, chapters, syn, report):
    """Re-divide shifted boundaries and reorder chapters onto the Synodal."""
    out = dict(chapters)
    for syn_ch, ours in CHAPTER_ORDER.get(book_id, {}).items():
        if _max(chapters[ours]) != syn.get(syn_ch):
            report.append(f'{book_id}: chapter order {ours}->{syn_ch} refused '
                          f'({_max(chapters[ours])} vs Synodal {syn.get(syn_ch)})')
            return align_shifts(book_id, chapters, syn, report)
    for syn_ch, ours in CHAPTER_ORDER.get(book_id, {}).items():
        out[syn_ch] = chapters[ours]
    return align_shifts(book_id, out, syn, report)


def align_shifts(book_id, chapters, syn, report):
    out = {c: list(v) for c, v in chapters.items()}
    for n in BOUNDARY_SHIFTS.get(book_id, []):
        a, b2 = out[n], out[n + 1]
        d = syn[n] - _max(a)
        d2 = _max(b2) - syn[n + 1]
        if d == 0 and d2 == 0:
            continue
        if d != d2:
            report.append(f'{book_id} {n}/{n + 1}: not a pure shift '
                          f'(N {d:+}, N+1 {d2:+}), left as is')
            continue
        if d > 0:      # the next chapter's first d verses belong to N
            moved = [v for v in b2 if re.match(r'\d', v[0]) and _num(v[0]) <= d]
            last = _max(a)
            out[n] = a + [(_relabel(l, last), t) for l, t in moved]
            out[n + 1] = [(_relabel(l, -d), t) for l, t in b2 if (l, t) not in moved]
        else:          # N's last -d verses belong to the next chapter
            k = -d
            cut = _max(a) - k
            moved = [v for v in a if re.match(r'\d', v[0]) and _num(v[0]) > cut]
            out[n] = [v for v in a if v not in moved]
            out[n + 1] = ([(_relabel(l, -cut), t) for l, t in moved] +
                          [(_relabel(l, k), t) for l, t in b2])
        report.append(f'{book_id} {n}/{n + 1}: re-divided by {d:+}')
    return out


def special_cases(book_id, chapters):
    out = {c: list(v) for c, v in chapters.items()}
    if book_id == 63:   # Romans: the doxology 16:25-27 is the Synodal 14:24-26
        dox = [(l, t) for l, t in out[16] if _num(l) >= 25]
        out[16] = [(l, t) for l, t in out[16] if _num(l) < 25]
        out[14] = out[14] + [(_relabel(l, -1), t) for l, t in dox]
    if book_id == 44:   # Sirach: the prologue is "1-1g", the first verse "1h"
        first = out[1]
        k = next(i for i, (l, _) in enumerate(first) if l == '1h')
        out[1] = ([(f'Prologue {i + 1}', t) for i, (_, t) in enumerate(first[:k])] +
                  [('1', first[k][1])] + first[k + 1:])
    if book_id == 23:   # Isaiah: Synodal 64:1 is the end of Brenton's 63:19
        v63 = out[63]
        k = next(i for i, (l, _) in enumerate(v63) if l == '19')
        text = v63[k][1]
        cut = text.index('If thou wouldest open the heaven')
        out[63] = v63[:k] + [('19', text[:cut].strip())] + v63[k + 1:]
        out[64] = [('1', text[cut:].strip())] + [(_relabel(l, 1), t) for l, t in out[64]]
    if book_id == 16:   # Nehemiah: Brenton 3:33-37 = Synodal 4:1-5; Synodal 4:6
        moved = [(l, t) for l, t in out[3] if _num(l) >= 33]    # has no LXX verse
        out[3] = [(l, t) for l, t in out[3] if _num(l) < 33]
        out[4] = ([(_relabel(l, -32), t) for l, t in moved] +
                  [(_relabel(l, 6), t) for l, t in out[4]])
    if book_id == 20:   # Brenton's editorial bracket split by the 24/30 move
        out[24] = [(l, t.replace('[', '', 1) if l == '22a' else t) for l, t in out[24]]
        out[30] = [(l, t.replace('.]', '.', 1) if l == '1' else t) for l, t in out[30]]
    return out


def main(brenton_dir, kjv_dir, db_path):
    b, k = read_usfm(brenton_dir), read_usfm(kjv_dir)
    db = sqlite3.connect(db_path)
    db.executescript('''
        DROP TABLE IF EXISTS bible_bk;
        DROP TABLE IF EXISTS bible_book_bk;
        CREATE TABLE bible_bk (_id INTEGER, name_book TEXT, azbyka_link TEXT);
        CREATE TABLE bible_book_bk (_id INTEGER, id_bible INTEGER, chapter_name TEXT,
                                    chapter_id INTEGER, chapter_text TEXT);
    ''')
    row = 0
    report = []
    for book_id in sorted(BOOKS):
        name = BOOKS[book_id][2]
        db.execute('INSERT INTO bible_bk VALUES (?, ?, NULL)', (book_id, name))
        chapters = special_cases(book_id, synodal_chapters(book_id, b, k))
        if book_id in BOUNDARY_SHIFTS or book_id in CHAPTER_ORDER:
            chapters = align(book_id, chapters, synodal_max(db, book_id), report)
        for ch in sorted(chapters):
            verses = chapters[ch]
            if not verses:
                continue
            row += 1
            text = ''.join(f'<p>{label}\u00a0{t}\r\n' for label, t in verses)
            cname = f'Psalm {ch}' if book_id == 19 else f'Chapter {ch}'
            db.execute('INSERT INTO bible_book_bk VALUES (?, ?, ?, ?, ?)',
                       (row, book_id, cname, ch, text))
        written = sum(1 for c in chapters if chapters[c])
        syn = db.execute('SELECT count(*) FROM bible_book WHERE id_bible = ?',
                         (book_id,)).fetchone()[0]
        if syn != written:
            report.append(f'{book_id} {name}: {written} chapters vs Synodal {syn}')
    db.commit()
    print(f'{len(BOOKS)} books, {row} chapters written')
    for line in report:
        print('  differs:', line)


if __name__ == '__main__':
    main(*sys.argv[1:4])
