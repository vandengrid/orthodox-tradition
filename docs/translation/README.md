# Translating the reference content

The app's reference content — saints' lives, icon histories, the Theophan readings, the dictionary
and the articles — was authored in Russian and ships in Russian. This folder holds the rules for
translating it into other languages, one language at a time, without ever leaving a reader with a
blank page.

- **This file** — the rules every language shares: where translations live, how they reach the
  database, the markup, the credits, and how a translation is checked.
- **`<LANG>_TRANSLATION.md`** — one guide per language: register, spelling, names and the glossary.
  [EN_TRANSLATION.md](EN_TRANSLATION.md) is the first.

Prayers, akathists and the Bible are **not** covered here. They are liturgical or scriptural texts
with their own rules (public-domain or permitted editions only, never machine-translated); see the
prayer and Bible sections of the repository `CLAUDE.md`.

## 1. Sources: a ready translation first, our own second

For every entry, look for an existing translation in this order before translating anything:

1. a text the Russian Orthodox Church Outside of Russia (ROCOR) publishes under terms that allow
   bundling in a free, open-source app (public domain, an open licence, or written permission);
2. the same from the Orthodox Church in America (OCA);
3. otherwise, a **complete translation of the bundled Russian text** — the whole entry, not a
   summary.

**State of the search for English (2026-12-18).** No ROCOR or OCA lives can be bundled today:

| Source | Terms | Usable |
| --- | --- | --- |
| oca.org *Lives of the Saints* | "copyrighted material and may not be reproduced in print or electronic form without written permission" (parish bulletins excepted) | no |
| synod.com (ROCOR Synod of Bishops) | publishes no lives | — |
| fatheralexander.org (ROCOR Missionary Leaflets, Holy Trinity Orthodox Mission) | "Copyright © Holy Trinity Orthodox Mission", no grant | no, unless permission is given |
| orthodox.net (ROCOR parish, McKinney TX) | "All rights reserved" | no, unless permission is given |
| tyoos.org (Holy Transfiguration Monastery) | reproduction forbidden without written permission | no |

So every English entry is, for now, our own complete translation. If a rights holder later grants
permission, its text replaces ours row by row, with its own credit (section 5).

## 2. Database layout

The Russian text stays exactly where it is, in the original tables. That is the source of every
translation and the fallback for every language. Each translated table gets **one sibling table** that
holds every language, keyed by the original row id and a language code:

```
description_holiday            (_id, name, name_title, holiday_description, link_source)   -- Russian
description_holiday_l10n       (_id, lang, name, name_title, holiday_description,
                                src_name, src_url, src_license, src_license_url, src_note,
                                ru_sha1, ai_translation)
PRIMARY KEY (_id, lang)        WITHOUT ROWID
```

(No secondary index: the list and search join on the primary key, and the list is ordered in a
temporary B-tree either way.)

The same shape serves the other content tables when their turn comes (`think_feofan_l10n`,
`termin_description_l10n`, `description_other_l10n`, `holiday_lessons_l10n`): the original's text
columns, plus the provenance columns and `ru_sha1`.

Why this shape:

- **A new language is new rows, not new columns or tables.** No schema change, no code change in the
  repository layer.
- **Fallback is per row.** The reader asks for `(id, lang)`; when there is no such row, it shows the
  Russian row. A language can ship partly translated (the September pilot) and never shows a blank.
- **Provenance is per row**, so our translations and any permitted third-party translation can sit in
  the same language and each shows its own credit.
- **`ru_sha1`** is the SHA-1 of the Russian body the translation was made from. When the Russian text
  is corrected later, the build refuses the translations that have gone stale (unless told to ship
  them with a note in their credit).
- **`ai_translation`** is `y` for a text produced by our (machine-assisted) translation and `n` for
  one published as is by its source. Every translation file is `y` unless its entry's `credits` in
  `content/replacements/` say `"ai_translation": "n"`; `content_sources` carries the same flag for a
  Russian text taken from another source (`y` when the Russian is our translation of it). The app
  stores it for a reader notice; the notice itself is decided separately.
- The Russian tables are untouched, so nothing that reads them today changes.

(The prayers use per-language tables instead, `prayers_{lang}_{kind}`, because each prayer edition is
a different book with its own contents. Reference content is one book in many languages, which is
what the `_l10n` table models.)

## 3. Where translations live

The database is a build product. **The translations' source of truth is one text file per entry per
language**, reviewed and diffed like code:

```
content/l10n/<table>/<lang>/<id>.txt
```

Each file is a small header, a line `---`, and the body:

```
name: Hieromartyr Hermogenes (Dolganev), Bishop of Tobolsk and Siberia
ru_sha1: 3f2a…
---
<b>Hieromartyr Hermogenes (Dolganev), Bishop of Tobolsk and Siberia</b>

Hieromartyr Hermogenes (in the world George Efremovich Dolganov) …
```

- `name` is the entry's title as the list shows it. `name_title` (the category, e.g. *Hieromartyrs*)
  is **not** written per file: the build fills it from the language's category table in
  `tool/content_l10n/categories.json`, so a category is spelled the same everywhere.
- `ru_sha1` is written by `prepare` and must be left as it is.
- The provenance (`src_*`) is not written per file either; the build fills it from
  `tool/content_l10n/credits.json` for the language, with the Russian original's URL as `src_url`.

## 4. Tooling

`tool/content_l10n/content_l10n.py`:

| Command | What it does |
| --- | --- |
| `prepare --table description_holiday --lang en --month 10 [--month 11 …]` | Writes one work file per entry linked from those months and not yet translated (the Russian text, its `ru_sha1`, the calendar's English name line) into the git-ignored `research/content-translation/src/`. |
| `prepare --rest [--exclude 490,560]` | The same for every entry with a text that is not translated yet, whether or not a calendar month links to it (movable feasts, synaxes); `--exclude` leaves out entries handled separately. |
| `check --lang en` | Validates every translation file (below). Exits non-zero on an error. |
| `rehash --ids 1422,1383` | After a correction of the Russian (section 5a) and the matching fix in the translation, records the corrected Russian's `ru_sha1` in the translation file. |
| `build [--allow-stale]` | Runs every check first and writes nothing if one fails. Then rebuilds every `_l10n` table from `content/l10n/` and writes `assets/db/calendar.db.gz`, **only if a row actually changed** (a no-op build leaves the file byte-identical). **Bump `AppDatabase._dbVersion` after a write.** A translation whose Russian has changed since (`ru_sha1`) is an error; with `--allow-stale` it ships, and its credit says the Russian has since been revised. |

`check` enforces, for every file:

- the header has `name` and `ru_sha1`, and the id exists in the Russian table;
- the body starts with `<b>` + the `name` + `</b>`, as the Russian does;
- the Russian has not changed since the translation (`ru_sha1`);
- **paragraph alignment**: the body has the same number of paragraphs (blank-line-separated blocks)
  and the same number of non-empty lines as the Russian, so a reviewer, or a later translator into a
  third language, can read the two side by side;
- **paragraph by paragraph**: the same tags in the same order, a length within 0.6–1.9 of the
  Russian paragraph within 0.75–1.7 and not below 0.65 of the entry's own median (for paragraphs of
  80+ characters; on the September set every real paragraph lies within 0.84–1.54), and
  every number of three or more digits present (a warning; "9 000" and "9,000" count as the same);
- no Cyrillic letters (for a language written in another script);
- the language guide's **forbidden forms** (`tool/content_l10n/glossary_<lang>.json`) do not appear;
- the language has a credit for the table in `credits.json` (every `src_*` key) and a category name in
  `categories.json` for every category its entries use.

**A language written in Cyrillic** (Ukrainian, Serbian, Bulgarian) needs a
`glossary_<lang>.json` with `"no_cyrillic": false`, or every file fails the Cyrillic check.

`check` proves structure, not completeness: a reordered pair of similar paragraphs, or a gutted
paragraph under 80 characters, passes it. Those are left to the side-by-side review (section 7).

**Adding a language** is: the files under `content/l10n/description_holiday/<lang>/`, its entries in
`credits.json` (only `{site}` and `{url}` may be used in the templates) and `categories.json`, a
`glossary_<lang>.json` and a `<LANG>_TRANSLATION.md`. No code change if the language is one of those
in `kLanguageEndonyms` (`lib/l10n/labels.dart`); otherwise add its endonym there, or the reader's
language switch shows the upper-case code.

A no-op build leaves the gzip byte-identical, but a change followed by its revert does not (SQLite's
counters move); to undo a build, `git checkout assets/db/calendar.db.gz`.

## 5. Credits

Every translated row carries its provenance, shown behind the reader's **info** button, the same way
the prayers show theirs. For our own translations:

- **Source**: the translation and the original it was made from, e.g. *English translation by
  Vandengrid LLC of the Russian text published by azbyka.ru*;
- **URL**: the Russian original's address (the `link_source` of the Russian row);
- **Licence**: the translation's own licence (MIT, as the app) and the Russian text's, as bundled
  from the upstream app (Apache License 2.0), with the upstream app named in the language of the
  credit;
- **Note**: what a reader should know about the translation (names follow ROCOR usage; Scripture
  quoted from the app's public-domain English Bibles; nothing is shortened).

The Russian row keeps its existing source line under the text, and its info panel credits the site
it was published on, with the upstream app's Apache licence.

## 5a. Corrections of the Russian source

The Russian texts sometimes carry a plain mistake: a one-letter slip in a name, a wrong year, a wrong
century. Translators translate what the Russian says and list every suspected mistake in their batch
notes. Each one is then **validated against authoritative sources**: ROCOR, the OCA, the Russian
Orthodox Church (patriarchia.ru, the «Православная энциклопедия» at pravenc.ru, days.pravoslavie.ru)
and Wikipedia. The site the Russian text came from does not count as confirmation on its own.

Only a **confirmed** mistake (a source clearly gives the right form, and the text is in error rather
than following another tradition) is corrected, and then in **every** language at once:

- the Russian fix goes into `content/corrections/<table>.json` — `{id, find, replace, notes: {ru,
  en, …}, sources: [urls]}` (optional `field`: the title or body column, default the body; optional
  `count`, default 1). `sources` may be `["(evident from the text itself)"]` only for misprints. The
  tools apply it to the Russian row on every run, idempotently, so the database stays a build
  product. Two rules keep that true, and the tools enforce both: `find` may not occur inside
  `replace` (widen `find` instead), and a deletion (empty `replace`) carries an `anchor`, the text
  that stands next to the deleted span afterwards. `check` applies the corrections twice and fails
  if the second pass changes anything;
- each translation is fixed the same way, then `rehash` records the corrected Russian's sha1;
- the reader's **info** panel shows the note in the reader's language, under the editorial note
  (table `content_corrections (tbl, _id, lang, note)`), e.g. *Corrected: the Russian source has
  “Theodosia” for Theodota.* A note repeated for several fixes in one entry is shown once with its
  count (×9); a misprint's English note reads *Corrected a misprint in the Russian source.*

Alternative traditions and unverifiable claims are **not** corrected; they stay as written and in the
notes.

A passage that is plainly disputed but cannot be repaired by a minimal fix (e.g. a life that merges
two people) gets a **note-only** correction: `{id, note_only: true, anchor, notes, sources}`. The
text stays as written; the anchor (a phrase of the disputed passage) must be present; the reader
sees the note.

## 5b. A life from another source

An entry may carry its text from another source instead of the upstream Russian one, in both
languages, when that source allows reuse: twelve entries do (Pravoslavie.Ru, OrthodoxWiki,
Wikipedia, pck.kz, sobor.by). Where the source is in English (OrthodoxWiki, English Wikipedia) the
English is published as is (`credits.en.ai_translation: "n"`, and the house glossary applies to its
title only) and the Russian is our translation, made in the register of the app's Russian lives and
with the Russian Wikipedia article on the same saint as a co-source for wording; a source's own
English page may be linked with `credits.en.src_url`.

- `content/replacements/<table>.json` lists each one: `id`, `what` (why), `body_file` (the new
  Russian text, a file under `content/replacements/`, starting with `<b>` + the entry's title),
  `source` (`name`, `url` — the article itself —, `license` — the source's own terms —,
  `license_url` — where those terms are stated), `notes` (`ru`, `en`: shown in the info panel) and
  `credits` (per language, the fields of `credits.json` that differ for this entry).
- Every tool applies the replacements before the corrections (`open_db`, `build`): the row's text
  and `link_source` are set from the file, and the `content_sources` table carries the Russian
  credit the app shows. Applying them is idempotent.
- The translation is then made from the new Russian text as usual (`prepare`, `check`), and its
  credit comes from the entry's `credits`, not from the upstream template.
- The source must allow reuse (an open licence such as CC BY-SA, or reuse with a reference such as
  Pravoslavie.Ru's "При перепечатке ссылка на Православие.Ru обязательна"), and the new text must be about the same saint or icon: a life
  from a church source, or an article (or its life section) from an Orthodox or general encyclopedia.

## 6. Rules for every language

1. **Translate the whole entry.** Nothing is summarized, shortened, "improved" or added. Every fact,
   date, place and quotation in the Russian appears in the translation.
2. **One paragraph for one paragraph.** Keep the paragraph breaks exactly; do not merge or split.
3. **Keep the markup.** The `<b>` title line stays first; any other tags stay around the same words.
4. **Faithful, not literal.** Write the sentence a native writer of church prose would write, carrying
   the same meaning and the same weight. Russian word order and participle chains are rebuilt, not
   copied.
5. **Don't correct the source in the text.** If the Russian contradicts itself or is plainly wrong (a
   surname spelled two ways, a date that disagrees with the title), translate what it says and record
   the problem in the batch notes, with the exact Russian snippet. Confirmed mistakes are then
   corrected in all languages at once, with a note for the reader (section 5a).
6. **Names follow the church's own usage in that language** (for English: ROCOR first, OCA where ROCOR
   has no form). A saint's name must match the name the calendar already shows for that saint.
   The calendar is not always consistent with itself, so **a corpus-wide replacement of a name must
   skip every entry whose own calendar line spells it otherwise**; never decide a spelling by
   counting the calendar as a whole.
7. **Scripture is quoted from an edition, not translated afresh.** Use the public-domain Bible the app
   ships for that language, at the reference the Russian gives (adjusting numbering only as the
   language guide says).
8. **Hymns and prayers quoted inside an entry** (a troparion, a line of an akathist) are translated
   with the entry, in the language's liturgical register, and listed in `NOTES.md` so a reviewer
   looks at each one.
9. **Pious formulas keep their weight.** "Святой", "преподобный", "блаженной памяти", the † before a
   date of repose: render each as the language guide says, never drop it.
10. **No machine shortcuts that change meaning.** Every entry is read through against the Russian
    before it is committed.

## 7. Review

A batch is ready for a human when:

1. `check` passes with no errors;
2. a first reviewer has read a stratified sample side by side with the Russian (every category, long
   and short entries) and the batch's `NOTES.md`, and the findings are fixed;
3. a second reviewer, who did not see the first review's sample, has done the same, and those
   findings are fixed;
4. a human reads it in the app.

Review files are kept with the batch notes, not in the repository.
