"""The readings engine's reference model.

Learns the readings tables from the stored years of the bundled database and
predicts any day by the Typikon rules; lib/calendar/readings_engine.dart is a
line-for-line port of predict().  See tool/lectionary/README.md.

    python -I tool/lectionary/model.py <calendar.db>      # held-out scores
"""
import collections, datetime as dt, os, re, sqlite3, sys

YEARS = (2022, 2023, 2024, 2025, 2026)
D = dt.timedelta
LINK = re.compile(r'<a href="activity-run://GospelReadingActivityHost\?name=([^"]*)">[^<]*</a>')
c = sqlite3.connect(os.environ['OW_CALENDAR_DB'] if 'OW_CALENDAR_DB' in os.environ
                    else sys.argv[1])


def orthodox_easter(y):  # Julian computus -> Gregorian date (1900-2099)
    a, b, cc = y % 4, y % 7, y % 19
    d = (19 * cc + 15) % 30
    e = (2 * a + 4 * b - d + 34) % 7
    month = (d + e + 114) // 31
    day = (d + e + 114) % 31 + 1
    return dt.date(y, month, day) + dt.timedelta(days=13)


def is_epistle(cite):
    return not re.match(r'(Мф|Мк|Лк|Ин)\.,', cite)


# ---------------------------------------------------------------- calendar keys
def gov_pascha(d):
    p = orthodox_easter(d.year)
    return p if d >= p else orthodox_easter(d.year - 1)


def next_pascha(d):
    p = orthodox_easter(d.year)
    return p if d <= p else orthodox_easter(d.year + 1)


def wd(d):            # Sun=0 … Sat=6
    return (d.weekday() + 1) % 7


def gov_sunday(d):
    return d - D(days=wd(d))


def season(d):
    off = (d - gov_pascha(d)).days
    to_next = (d - next_pascha(d)).days
    if 0 <= off <= 56:
        return 'P'
    if -70 <= to_next <= -1:
        return 'T'
    return 'O'


def matthew_week(d):       # All Saints week = 1
    all_saints = gov_pascha(d) + D(days=56)
    return (gov_sunday(d) - all_saints).days // 7 + 1


def sunday_after_exaltation(d):
    """The Sunday after the Exaltation (Sep 28 - Oct 4) of the church year d is in."""
    gp = gov_pascha(d)
    exalt = dt.date(gp.year, 9, 27)
    delta = (7 - wd(exalt)) % 7
    return exalt + D(days=delta if delta else 7)


def luke_week(d):
    """Gospel key: Matthew/Mark weeks until the Lukan jump, which starts on the
    Monday after the Sunday after the Exaltation; Lukan Sunday 1 is the next one."""
    gs = gov_sunday(d)
    sae = sunday_after_exaltation(d)
    if wd(d) == 0:
        n = (d - sae).days // 7
    else:
        n = (gs - sae).days // 7 + 1
    if n >= 1:
        return ('L', n)
    return ('M', matthew_week(d))


def back_from_publican(d):  # 1 = the week before Publican Sunday
    publican = next_pascha(d) - D(days=70)
    return (publican - gov_sunday(d)).days // 7


def theophany_sunday(d):    # the first Sunday on/after Theophany (Jan 19) of d's winter
    th = dt.date(next_pascha(d).year, 1, 19)
    return th + D(days=(7 - wd(th)) % 7)


def winter_after_theophany(d):
    """Weekdays of the weeks after Theophany, and the Sundays after the first one."""
    ts = theophany_sunday(d)
    if d >= next_pascha(d) - D(days=70):
        return False
    th = dt.date(next_pascha(d).year, 1, 19)
    return d > th if wd(d) else d > ts


def winter_weeks(d):
    """Week numbers read after Theophany, counted back from Publican Sunday:
    33, 32, 31, 30 ...; in a long winter (5+ weeks) the 17th week is inserted
    before the 32nd (the Canaanite woman Sunday)."""
    publican = next_pascha(d) - D(days=70)
    n = (publican - theophany_sunday(d)).days // 7
    seq = [33, 32, 31, 30, 29, 28, 27, 26]
    if n >= 5:
        seq = [33, 32, 17, 31, 30, 29, 28, 27]
    return seq


def cycle_keys(d):
    """(epistle key, gospel key) into the week tables."""
    if winter_after_theophany(d):
        b = back_from_publican(d)
        seq = winter_weeks(d)
        if wd(d) and gov_sunday(d) < theophany_sunday(d):
            # The days between Theophany and the next Sunday keep the running
            # count, capped at the 33rd week -- and at the 32nd when the week
            # after is already the last before the Publican.
            w = min(matthew_week(d) + 1, 33 if b > 2 else 32)
            return (w - 1, wd(d)), ((('L', w - 17) if w >= 18 else ('M', w - 1)), wd(d))
        if wd(d) == 0:
            s = seq[b]                       # Sunday number
            return (s, 0), ((('L', s - 17) if s >= 18 else ('M', s)), 0)
        w = seq[b - 1]                       # week number
        return (w - 1, wd(d)), ((('L', w - 17) if w >= 18 else ('M', w - 1)), wd(d))
    return (matthew_week(d), wd(d)), (luke_week(d), wd(d))


# ---------------------------------------------------------------- segments
def norm(seg):
    t = LINK.sub(lambda m: f'[{m.group(1)}]', seg)
    t = t.replace('–', '-').replace('—', '-')
    t = re.sub(r'\s*-\s*', '-', t)
    t = re.sub(r'\s+', ' ', t).strip()
    return t


def segments(html):
    raw = (html or '').replace('\r', '')
    return [s.strip() for s in re.split(r'\n\s*\n', raw) if s.strip()]


def cites(seg):
    return LINK.findall(seg)


def label(seg):
    first = seg.split('\n', 1)[0]
    return norm(LINK.sub('', first)).strip(' ,')


def is_sunday_matins(seg):
    return re.search(r'Ев\.\s*\d+-е', label(seg)) is not None


def lit_pair(seg):
    cs = cites(seg)
    eps = [x for x in cs if is_epistle(x)]
    gos = [x for x in cs if not is_epistle(x)]
    if len(eps) == 1 and len(gos) == 1 and len(cs) == 2:
        return eps[0], gos[0]
    return None


def ckey(seg):
    cs = cites(seg)
    return tuple(cs) if cs else norm(seg)


def days(years):
    for y in years:
        for m, d, h in c.execute(f'select month, day, gr{y} from data_calendar'):
            try:
                yield dt.date(y, m, d), h or ''
            except ValueError:
                pass


ALL = list(days(YEARS))
BY_DATE = {date: h for date, h in ALL}


# ---------------------------------------------------------------- training
def train(years):
    md_segs = collections.defaultdict(lambda: collections.defaultdict(set))   # md -> norm -> {years}
    raw_of = {}
    off_segs = collections.defaultdict(lambda: collections.defaultdict(set))  # offset -> norm -> {years}
    for date, h in ALL:
        if date.year not in years:
            continue
        for s in segments(h):
            n = ckey(s)
            raw_of.setdefault(n, s)
            md_segs[(date.month, date.day)][n].add(date.year)
            if season(date) in 'TP':
                key = (date - (next_pascha(date) if season(date) == 'T' else gov_pascha(date))).days
                off_segs[key][n].add(date.year)

    def is_fixed(date, n):
        return len(md_segs[(date.month, date.day)][n]) >= 2

    # ordinary-time Liturgy pairs, voted by key
    ep = collections.defaultdict(collections.Counter)
    go = collections.defaultdict(collections.Counter)
    matins = {}                                          # N -> raw segment
    for date, h in ALL:
        if date.year not in years:
            continue
        for s in segments(h):
            if is_sunday_matins(s):
                num = int(re.search(r'Ев\.\s*(\d+)-е', label(s)).group(1))
                matins.setdefault(num, s)
        if season(date) != 'O':
            continue

        def vote(day, p):
            if season(day) != 'O':
                return
            ek, gk = cycle_keys(day)
            ep[ek][p[0]] += 1
            go[gk][p[1]] += 1

        segs = segments(h)
        forward = next((s for s in segs if re.match(r'^-?за\s', label(s)) and ' и за ' in label(s)), None)
        own_done = False
        for i, s in enumerate(segs):
            n = ckey(s)
            lab = label(s)
            p = lit_pair(s)
            if not p:
                continue
            sp = special_for(date)
            if sp and sp[4] in p:
                continue                               # a date-window commemoration
            if lab.startswith('и за') and 'под зачало' in lab:
                vote(date + D(days=1), p)              # tomorrow's, read today
                continue
            if forward is not None:
                if s is forward:
                    vote(date, p); own_done = True
                elif lab == '' and not own_done:
                    vote(date - D(days=1), p)          # yesterday's, read today
                continue
            if lab.startswith('Ряд') and not own_done:
                vote(date, p); own_done = True; continue
            if own_done or is_fixed(date, n) or 'под зачало' in lab:
                continue
            if lab not in CYCLE_LABELS:
                continue
            vote(date, p)
            own_done = True
    cycle_cites = set()
    for tab in (ep, go):
        for cnt in tab.values():
            cycle_cites.update(cnt)
    for n, ys in [(n, ys) for k in off_segs for n, ys in off_segs[k].items()]:
        if len(ys) >= 2 and isinstance(n, tuple):
            cycle_cites.update(n)
    for seg in matins.values():
        cycle_cites.update(cites(seg))
    return dict(specials=learn_specials(years), cycle_cites=cycle_cites, md_segs=md_segs, raw_of=raw_of, off_segs=off_segs, ep=ep, go=go,
                matins=matins, years=years)


def top(counter):
    return counter.most_common(1)[0][0] if counter else None


def matins_number(date):
    """Resurrection Gospel number for an ordinary/Triodion Sunday."""
    pent = gov_pascha(date) + D(days=49)
    k = (date - pent).days // 7          # All Saints = 1
    return (k - 1) % 11 + 1


CYCLE_LABELS = ('', 'Лит.-', 'Ряд.:', 'Лит.', 'Ряд.')


def is_displaced(seg):
    return re.match(r'^(и\s*)?-?\s*за\s', label(seg)) is not None


def menaion_from(date_src, M):
    """Fixed-date segments of one stored day: drop the cycle Liturgy, Sunday
    matins and readings displaced from a neighbouring day."""
    out = []
    md = (date_src.month, date_src.day)
    sea = season(date_src)
    off = None
    if sea in 'TP':
        off = (date_src - (next_pascha(date_src) if sea == 'T' else gov_pascha(date_src))).days
    for s in segments(BY_DATE[date_src]):
        n = ckey(s)
        if is_sunday_matins(s) or is_displaced(s):
            continue
        seen = len(M['md_segs'][md][n])
        if seen < 2 and label(s) in CYCLE_LABELS and lit_pair(s):
            continue                       # the day's own cycle reading
        if off is not None and len(M['off_segs'][off][n]) >= 2:
            continue                       # a Triodion / Pentecostarion block
        cs = cites(s)
        if seen < 2 and cs and set(cs) <= M['cycle_cites']:
            continue                       # a cycle reading under another label
        if off is not None and not cs and seen < 2:
            continue                       # season text (e.g. Presanctified)
        sp = special_for(date_src)
        if sp and sp[4] in cs:
            continue                       # a date-window commemoration
        out.append(s)
    return out


# Pascha offsets with no Menaion readings: Lazarus Saturday to Thomas Sunday
# eve (Holy and Bright weeks), Ascension, Pentecost, Holy Spirit Monday.
NO_MENAION = set(range(-8, 7)) | {39, 49, 50}


def pascha_offset(d):
    s = season(d)
    if s == 'T':
        return (d - next_pascha(d)).days
    if s == 'P':
        return (d - gov_pascha(d)).days
    return None


def menaion_suppressed(d):
    return pascha_offset(d) in NO_MENAION and (d.month, d.day) != (4, 7)


# The days around the Nativity and Theophany eves are laid out differently when
# the eve falls on a Saturday or Sunday (the Royal Hours move to the Friday), so
# their Menaion is taken from a year whose eve fell the same way.
EVE_WINDOWS = {(1, dd): (1, 6) for dd in range(2, 8)}
EVE_WINDOWS.update({(1, dd): (1, 18) for dd in range(14, 21)})


def eve_weekend(year, eve):
    return wd(dt.date(year, *eve)) in (0, 6)


def alt_of(date):
    eve = EVE_WINDOWS.get((date.month, date.day))
    return eve is not None and eve_weekend(date.year, eve)


def menaion(date, M):
    if menaion_suppressed(date):
        return []
    return menaion_raw(date.month, date.day, wd(date) == 0, M, alt_of(date))


def menaion_raw(m, d, sunday, M, alt=False):
    key = ('menaion', m, d, sunday, alt)
    if key not in M:
        M[key] = []
        for src in menaion_sources_md(m, d, sunday, M, alt):
            segs = menaion_from(src, M)
            if segs:
                M[key] = segs
                break
    return M[key]


def menaion_sources(date, M):
    return menaion_sources_md(date.month, date.day, wd(date) == 0, M, alt_of(date))


def menaion_sources_md(m, d, sunday, M, alt=False):
    """Training-year days for date's month/day, best first: ordinary-season
    weekdays, then the most recent; days with suppressed Menaion are skipped."""
    cands = []
    for y in M['years']:
        try:
            src = dt.date(y, m, d)
        except ValueError:
            continue
        if menaion_suppressed(src):
            continue
        eve = EVE_WINDOWS.get((m, d))
        rank = (eve is None or eve_weekend(y, eve) == alt,
                season(src) == 'O', (wd(src) == 0) == sunday, y)
        cands.append((rank, src))
    return [src for _, src in sorted(cands, reverse=True)]


def menaion_source(date, M):
    srcs = menaion_sources(date, M)
    return srcs[0] if srcs else None


LORD = {(1, 7), (1, 19), (8, 19), (9, 27)}     # feasts of the Lord replace Sunday

# Date-window commemorations: (name, weekday Sun=0/Sat=6, first (m, d), last (m, d),
# key citation, how it combines with the day's cycle reading:
#   'replace' - its Liturgy readings replace the cycle reading,
#   'first'   - read first, the cycle follows as "Ряд.:",
#   'after'   - the cycle reading first, the commemoration after it.)
SPECIALS = [
    ('forefathers',           0, (12, 24), (12, 30), 'Кол.,III:4-11', 'replace'),
    ('sun-before-nativity',   0, (12, 31), (1, 6),  'Евр.,XI:9-10,17-23,32-40', 'replace'),
    ('sat-before-nativity',   6, (12, 31), (1, 6),  'Гал.,III:8-12', 'first'),
    ('sun-after-nativity',    0, (1, 8),   (1, 13), 'Гал.,I:11-19', 'replace'),
    ('sat-after-nativity',    6, (1, 8),   (1, 13), '1 Тим.,VI:11-16', 'first'),
    ('sun-before-theophany',  0, (1, 13),  (1, 18), '2 Тим.,IV:5-8', 'replace'),
    ('sat-before-theophany',  6, (1, 13),  (1, 18), '1 Тим.,III:14-IV:5', 'first'),
    ('sun-after-theophany',   0, (1, 20),  (1, 26), 'Еф.,IV:7-13', 'replace'),
    ('sat-after-theophany',   6, (1, 20),  (1, 26), 'Еф.,VI:10-17', 'first'),
    ('fathers-six-councils',  0, (7, 26),  (8, 1),  'Евр.,XIII:7-16', 'after'),
    ('sun-before-exaltation', 0, (9, 20),  (9, 26), 'Гал.,VI:11-18', 'first'),
    ('sat-before-exaltation', 6, (9, 20),  (9, 26), '1 Кор.,II:6-9', 'first'),
    ('sun-after-exaltation',  0, (9, 28),  (10, 4), 'Гал.,II:16-20', 'first'),
    ('sat-after-exaltation',  6, (9, 28),  (10, 4), '1 Кор.,I:26-29', 'first'),
    ('fathers-seventh-council', 0, (10, 22), (10, 28), 'Евр.,XIII:7-16', 'after'),
]


def in_window(date, first, last):
    md = (date.month, date.day)
    if first <= last:
        return first <= md <= last
    return md >= first or md <= last          # wraps over the new year


def special_for(date):
    for sp in SPECIALS:
        if wd(date) == sp[1] and in_window(date, sp[2], sp[3]):
            return sp
    return None


def learn_specials(years):
    """The stored segment of each special, from its most recent in-window day."""
    out = {}
    for date, h in sorted(ALL, reverse=True):
        if date.year not in years:
            continue
        sp = special_for(date)
        if not sp or sp[0] in out:
            continue
        for s in segments(h):
            if sp[4] in cites(s):
                out[sp[0]] = s
                break
    return out
ACC = {1: 'понедельник', 2: 'вторник', 3: 'среду', 4: 'четверг', 5: 'пятницу', 6: 'субботу'}


ANCHOR = LINK
ANCHORS = {}
for _d, _h in sorted(ALL):                    # the most recent spelling wins
    for _m in ANCHOR.finditer(_h):
        ANCHORS[_m.group(1)] = _m.group(0)


def link(c):
    return ANCHORS.get(c) or f'<a href="activity-run://GospelReadingActivityHost?name={c}">{c}</a>'


def pair_seg(lab, pair):
    lines = ([lab] if lab else []) + [link(pair[0]), link(pair[1])]
    return '\n'.join(lines)


def has_daily_cycle(d):
    """Ordinary time, or the Triodion weeks before Cheesefare Sunday."""
    off = pascha_offset(d)
    return season(d) == 'O' or (season(d) == 'T' and off <= -50)


def cycle_pair(date, M):
    if season(date) == 'T' and has_daily_cycle(date):
        off = pascha_offset(date)
        for n, ys in M['off_segs'][off].items():
            if len(ys) >= 2 and isinstance(n, tuple) and len(n) == 2:
                raw = M['raw_of'][n]
                if label(raw) in CYCLE_LABELS and lit_pair(raw):
                    return lit_pair(raw)
        return None
    if season(date) != 'O':
        return None
    ek, gk = cycle_keys(date)
    e, g = top(M['ep'][ek]), top(M['go'][gk])
    # never leave a day without its reading: fall back to the nearest earlier week
    for back in range(1, 4):
        if e and g:
            break
        if not e and isinstance(ek[0], int):
            e = top(M['ep'][(ek[0] - back, ek[1])])
        if not g:
            kind, n = gk[0]
            g = top(M['go'][((kind, n - back), gk[1])])
    return (e, g) if e and g else None


def sunday_filter(fixed):
    return [f for f in fixed if not label(f).startswith('Утр') and not label(f).startswith('* Если')]


def fixed_for(date, M):
    fixed = menaion(date, M)
    return sunday_filter(fixed) if wd(date) == 0 else fixed


def is_feast(date, M):
    """A fixed feast whose own Liturgy readings replace the day's cycle reading:
    on the source day, that day's own cycle reading is absent (read elsewhere)."""
    return feast_md(date.month, date.day, wd(date) == 0, M, alt_of(date))


def feast_md(m, d, sunday, M, alt=False):
    key = ('feast', m, d, sunday, alt)
    if key in M:
        return M[key]
    srcs = menaion_sources_md(m, d, sunday, M, alt)
    src = srcs[0] if srcs else None
    if src is not None and has_daily_cycle(src) and wd(src) != 0:
        own = cycle_pair(src, M)
        if own:
            have = set(cites(BY_DATE[src]))
            M[key] = own[0] not in have and own[1] not in have and any(
                lit_pair(s) for s in segments(BY_DATE[src]))
            return M[key]
    M[key] = any(lit_pair(f) and (label(f) in ('', 'Лит.-') or label(f).startswith('Лит.-'))
               for f in (lambda fx: sunday_filter(fx) if sunday else fx)(menaion_raw(m, d, sunday, M, alt)))
    return M[key]


def displaced_into(date, M):
    """(neighbour, pair, direction) for a neighbour's cycle reading moved here."""
    if not has_daily_cycle(date) or wd(date) == 0 or is_feast(date, M):
        return None
    nxt, prv = date + D(days=1), date - D(days=1)
    if has_daily_cycle(nxt) and wd(nxt) != 0 and is_feast(nxt, M):
        p = cycle_pair(nxt, M)
        if p:
            return nxt, p, 'back'
    if has_daily_cycle(prv) and wd(prv) != 0 and is_feast(prv, M):
        pp = prv - D(days=1)
        prev_ok = wd(pp) != 0 and has_daily_cycle(pp) and not is_feast(pp, M)
        if not prev_ok:
            p = cycle_pair(prv, M)
            if p:
                return prv, p, 'forward'
    return None


def predict(date, M):
    s = season(date)
    segs = []
    fixed = fixed_for(date, M)
    if s in 'TP':
        key = (date - (next_pascha(date) if s == 'T' else gov_pascha(date))).days
        cyc = [M['raw_of'][n] for n, ys in M['off_segs'][key].items()
               if len(ys) >= 2 and n not in {ckey(f) for f in fixed}]
        if s == 'T':
            cyc = [c for c in cyc if not is_sunday_matins(c)]
            if wd(date) == 0 and key < -7:
                m = M['matins'].get(matins_number(date))
                if m:
                    cyc.insert(0, m)
            if has_daily_cycle(date) and wd(date) != 0:
                own = cycle_pair(date, M)
                if own and is_feast(date, M):
                    cyc = [c for c in cyc if lit_pair(c) != own]
                mv = displaced_into(date, M)
                if mv:
                    cyc.append(pair_seg(f'и за {ACC[wd(mv[0])]} (под зачало):', mv[1]))
        return cyc + fixed
    md = (date.month, date.day)
    sunday = wd(date) == 0
    feast = is_feast(date, M)
    if sunday and not (feast and md in LORD):
        m = M['matins'].get(matins_number(date))
        if m:
            segs.append(m)
    own = cycle_pair(date, M)
    sp = special_for(date)
    sp_seg = M['specials'].get(sp[0]) if sp else None
    if sp_seg and not (feast and md in LORD):
        fixed = [f for f in fixed if sp[4] not in cites(f)]
        if sp[5] == 'replace':
            return segs + [sp_seg] + fixed
        if sp[5] == 'first':
            segs.append(sp_seg)
            if own:
                segs.append(pair_seg('Ряд.:', own))
            return segs + fixed
        if own:
            segs.append(pair_seg('Лит. -', own))
        return segs + [sp_seg] + fixed
    if own and (not feast or (sunday and md not in LORD)):
        mv = displaced_into(date, M)
        if mv and mv[2] == 'forward':
            segs.append(pair_seg('', mv[1]))
            segs.append(pair_seg(f'-за {ACC[wd(mv[0])]} и за {ACC[wd(date)]} (под зачало):', own))
        else:
            segs.append(pair_seg('Лит. -', own))
            if mv:
                segs.append(pair_seg(f'и за {ACC[wd(mv[0])]} (под зачало):', mv[1]))
    segs += fixed
    return segs


def cite_set(segs):
    return set(x for s in segs for x in cites(s))


def score(test_year, verbose_season=None, n_show=0):
    M = train([y for y in YEARS if y != test_year])
    tot = collections.Counter(); ok = collections.Counter(); shown = 0
    for date, h in ALL:
        if date.year != test_year:
            continue
        truth = cite_set(segments(h))
        if not truth:
            continue
        pred = cite_set(predict(date, M))
        s = season(date) + ('w' if s_w(date) else '')
        tot[s] += 1
        if pred == truth:
            ok[s] += 1
        elif verbose_season == s and shown < n_show:
            shown += 1
            print(f'{date} {date:%a}  missing {sorted(truth - pred)}  extra {sorted(pred - truth)}')
            for seg in segments(h):
                print('      |', norm(seg)[:150])
    return {k: f'{ok[k]}/{tot[k]}' for k in sorted(tot)}, sum(ok.values()), sum(tot.values())


def s_w(date):
    return season(date) == 'O' and (date.month <= 3 or (date.month == 12 and date.day >= 25))


if __name__ == '__main__':
    # model.py <calendar.db>                      leave-one-year-out scores
    # model.py <calendar.db> YEAR SEASON N        also print N misses (O, Ow, P, T)
    sys.stdout.reconfigure(encoding='utf-8')
    if len(sys.argv) > 4:
        print(score(int(sys.argv[2]), sys.argv[3], int(sys.argv[4])))
    else:
        for y in YEARS:
            bs, e, t = score(y)
            print(f'{y}: exact {e}/{t} ({100*e/t:.0f}%)  {bs}')
