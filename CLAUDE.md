# CLAUDE.md

Guidance for working in this repo. See [README.md](README.md) for the user-facing overview.

## What this is

A Flutter port of the Android app **«Православный календарь»** (Orthodox
Calendar) by Oleksandr Kotyuk. All content (calendar, prayers, Bible, saints) is
read-only and ships inside a bundled SQLite database.

- Upstream source: <https://github.com/AlexandrKozlovskiy/OrthodoxCalendar> (Java).
- The upstream app on Google Play: package `oleksandr.kotyuk.orthodoxcalendarfree`.

## The bundled database

| Thing | Where |
|-------|-------|
| Shipped asset | [assets/db/calendar.db.gz](assets/db/calendar.db.gz) — one gzip-compressed SQLite file (~20 MB compressed, ~87 MB inflated). |
| Inflate-on-launch | [lib/data/database.dart](lib/data/database.dart) — copies the asset into app support dir on first run (and on version change, see below). |
| Data access | [lib/data/repository.dart](lib/data/repository.dart) — `Repository` wraps every table. |

The upstream app does **not** ship a `.db`. It ships a set of zipped SQL scripts
(`assets/db/create*.zip`, each containing `*.sql` with `CREATE TABLE` +
`INSERT`s) and rebuilds them into `calendar.db` on the device. Our port
pre-builds those scripts into the single `calendar.db.gz` we bundle.

## Per-year calendar data (important quirk)

Per-day movable content lives in table **`data_calendar`**, keyed by
`(month, day)` — 366 rows incl. Feb 29. Movable fields are **precomputed per
year as separate columns**, not derived at runtime:

- `p{year}` — fast / meal rule, `p{year}_info` — its source note
- `r{year}` — week + tone (глас), e.g. "Седмица 30-я по Пятидесятнице. Глас 4-й"
- `tf{year}` — St. Theophan thought reference (an id)
- `gr{year}` — Gospel/Apostle readings HTML

Upstream rolls a **4-year window** (it drops the oldest year each release; the
2026 build holds 2023–2026). Our port instead *accumulates* years, so the DB
currently covers **2022–2026**.

Inside the stored window (`_minYear`..`_maxYear`, currently **2022–2026**) the
per-year columns are **authoritative** — they are the official Moscow Patriarchate
published fast/meal grid and the hand-checked readings — and `Repository.dayInfo`
/ `monthFasts` use them verbatim (the DB always wins, an override). **Outside that
window the week+tone (`r`) and the fast *season* (`p`) are computed at runtime**
from the date of Pascha by
[lib/calendar/movable_calendar.dart](lib/calendar/movable_calendar.dart), so the
calendar never runs out. These are not one-off data — they are movable-cycle
content (functions of Pascha), which is exactly why azbyka.ru can publish any
year. What is computed:

- **Tone (глас)** — `((weeksSinceGoverningPascha − 1) mod 8) + 1`, All Saints =
  tone 8, Bright Week on its own daily tones, Pascha toneless. **Exact** vs the
  stored data (1818/1818 rows).
- **Week label + number** — по Пасхе / по Пятидесятнице / Великого поста /
  pre-Lent / Bright / Holy Week, with the седмица↔неделя numbering convention that
  differs by season (по Пасхе: седмица follows its неделя; after Pentecost and in
  Lent: седмица is numbered by the coming Sunday). **Exact** vs stored (bar one
  upstream typo the engine actually gets right).
- **Fast season only** — Great Lent, Cheesefare, the four fasts, Wed/Fri, the
  fast-free (сплошные) weeks, the fixed feast exceptions. **±exact** (1825/1826;
  the one miss is an upstream inconsistency). The **meal degree** (рыба/масло/
  сухоядение) is computed as the **strict Typikon floor** (`_fastDegreeWord`):
  сухоядение on fast weekdays, масло on the Sat/Sun of a multi-day fast, and the
  fixed points of the Great-Lent arc (Clean Monday total, Lazarus caviar, Palm
  fish, Great Thu oil, Great Fri total, Great Sat wine). The finer relaxations
  flex to the *rank of the fixed feast landing that day* (a polyeleos saint
  lifting a weekday to oil/fish, the Apostles'/Nativity fish days) and cannot be
  derived from the movable cycle, so the stored per-year grid stays authoritative
  in-window (it overrides) and a computed day is **never laxer** than the grid —
  validated in `test/movable_calendar_test.dart` against all five stored years.
  The info line still says it was computed.
- **Fasting rules setting** ([lib/calendar/fast_rule.dart](lib/calendar/fast_rule.dart),
  Settings → Calendar): `mp` shows the stored `p{year}` grid (from 2025 the Moscow
  Patriarchate's official rop.ru grid); `typikon` shows the Typikon line that
  `p{year}_info` carries after «Ниже дополнительно приводится пост по Типикону»
  (2025–2026, on the days the two can differ), else the stored cell (2022–2024
  were compiled by the Typikon). Both stored readings follow the MP «Богослужебные
  указания», which add bracketed dates to the Typikon's great-saint list in the
  Nativity Fast (Nov [17, 19, 23, 27, 28], Dec [1, 3, 7, 10, 13, 15, 18] o.s.);
  the `typikon` rule takes those weekday relaxations back out (ordinary rule:
  сухоядение Mon/Wed/Fri, oil and wine Tue/Thu; never laxer). `mp` is shown
  exactly as stored. Out of window both use the computed floor. The
  Typikon rule keeps сухоядение in the text (no `layFast`). The default is
  `typikon` for both interface languages. Not on the onboarding screen,
  on purpose. Day view, its tint and the month grid all read the same rule.

- **St Theophan's daily thought (`tf`)** — the id into `think_feofan` is
  **computed** out-of-window by
  [lib/calendar/lectionary.dart](lib/calendar/lectionary.dart). `think_feofan` is
  a contiguous day-by-day walk of St Theophan's *Мысли на каждый день года*, so
  the whole pre-Lent→All-Saints band is exactly `87 + offsetFromPascha`; after
  Pentecost the thought rides the **reading столп** (`143 + 7·(bookWeek−1) +
  weekdayIndex`) whose book week carries the autumn Lukan **отступка**; eight
  great fixed feasts carry a dedicated thought. The computation **abstains** (no
  thought shown) on the genuinely ambiguous отступка *swing* weeks (Exaltation,
  pre-Nativity Forefathers/Fathers) and the post-Nativity Богоявленская window —
  where the upstream data itself двоит the thought. **1405/1670 stored days match,
  0 systematic errors** (`test/lectionary_test.dart`). The thought *text* stays
  Russian (a devotional-prose seam, like the saint-life pages — no PD ROCOR
  translation, and machine-translation is off-limits).

- **The readings (`gr`)** — **computed** out-of-window by
  [lib/calendar/readings_engine.dart](lib/calendar/readings_engine.dart): the
  cycle reading (Triodion/Pentecostarion by Pascha offset; after Pentecost the
  Epistle by week and the Gospel by the Lukan count; after Theophany counted back
  from the Publican, with the 17th week inserted in a long winter), the Sunday
  matins Gospel, the Menaion by date, the date-window Sundays/Saturdays and
  displacement "под зачало". The tables are learned from the stored years by
  [tool/lectionary/](tool/lectionary/README.md) and shipped as
  `assets/db/lectionary.json.gz`; regenerate them with `tool/lectionary/export.py`
  whenever the stored years change. Held out a year at a time: ~77% of days
  exact, 92–93% of citations, never an empty day
  (`test/readings_engine_test.dart`, which also pins the Dart port to the model's
  own output).

When you add a stored year from upstream's published data, bump `_maxYear` and the window takes
over from the computation for that year automatically (and re-run
`tool/lectionary/export.py` so the engine learns from it too). Guarded by
[test/movable_calendar_test.dart](test/movable_calendar_test.dart) and
[test/lectionary_test.dart](test/lectionary_test.dart), which validate the
computation against every stored 2022–2026 row. Immovable data
(`ru_*_holiday`, `tropari_kondaki_day`, `prayers_link`) is year-independent;
Pascha & movable feasts are computed in
[lib/calendar/pascha.dart](lib/calendar/pascha.dart).

Pascha sanity anchors: 2025-04-20, **2026-04-12** (the `r{year}` cell on Pascha
day is marked `#`). Tested in [test/widget_test.dart](test/widget_test.dart).

## How to add a year

Per-year data comes from the upstream project's published data. Upstream ships
its content as zipped SQL scripts (`assets/db/create3_0_*.zip`); `data_calendar`
is split across `create3_0_1/2/3.sql` (the CREATE is in `_1`). To add a year:

1. Note the SQL format: inserts use ``INSERT INTO `data_calendar` VALUES (...)``
   with **backtick** table names and **multi-line** values; files are UTF-8 (set
   `PYTHONIOENCODING=utf-8` on Windows or stdout cp1252 will choke).
2. Build those SQL files into a temp SQLite with Python's `sqlite3`
   (`executescript`), then `ALTER TABLE data_calendar ADD COLUMN` the new
   `p/p_info/r/tf/gr` columns on our `calendar.db` and `UPDATE ... WHERE month=? AND day=?`.
3. Re-gzip (standard gzip; the app reads it via `gzip.decode`) and replace the
   asset. Verify by decoding the gz back and querying the new columns.
4. Bump `Repository._maxYear`, update the README year window, and **bump
   `AppDatabase._dbVersion`** (see below) so existing installs refresh.

## DB update / migration on existing installs

`calendar.db.gz` only reaches an *existing* install if the inflated on-device
copy is rebuilt. Two mechanisms:

- **Upstream (Java):** `SQLiteOpenHelper.DATABASE_VERSION` in
  `DatabaseHelper.java` (104 at the 2026 release). Bumping it triggers
  `onUpgrade`, which `DROP`s `data_calendar` and the other year tables and
  re-runs the SQL scripts.
- **This port:** `AppDatabase._dbVersion` in
  [lib/data/database.dart](lib/data/database.dart), recorded in a sibling
  `calendar.db.version` file. On launch we re-inflate when the file is missing
  *or* the recorded version ≠ `_dbVersion`. **Always bump `_dbVersion` whenever
  you regenerate `calendar.db.gz`**, or users keep the stale DB.

## Other ported logic worth knowing

- [lib/data/gospel_reading.dart](lib/data/gospel_reading.dart) — resolves
  references like `2 Тим.,IV:9-22` (Roman-numeral chapters, cross-chapter ranges)
  into a `GospelReadingResult(title, reference, body, bookId, chapterId)`: the
  **book name** (app-bar title), the citation (subtitle), the verse HTML, and the
  reading's **starting chapter** (so it can be bookmarked). `resolve` takes a
  `translation` so the reading can be shown in either Bible translation.
- [lib/screens/reading_screen.dart](lib/screens/reading_screen.dart) — the reader
  a calendar reading opens in. It reads like a **Bible page** and carries the same
  controls: a **bookmark** that saves the reading's starting chapter as an ordinary
  Bible favorite (`toggleBibleFavorite`), a **source-info** button
  (`bibleInfoButton`), a **translation switch** (when the book exists in more than
  one — re-resolves this view only, never writes the default), plus the day/night
  toggle and the reading-settings gear, honouring the reader font/spacing live. It
  opens in the user's Bible translation. It **does not record the reading into the
  Bible history** (a liturgical reading is not chapter browsing). `gospelTitle`
  remains only as the app-bar fallback when a reference does not resolve to a book.
- [lib/router.dart](lib/router.dart) — handles in-content `activity-run://`
  links (saints, prayers, readings, fasts) embedded in the DB's HTML. A gospel
  reading is pushed onto the root navigator (`ReadingScreen`), so its back button
  returns to the calendar it was opened from.
- Not ported (Android-only): home-screen widgets, notifications, scheduled receivers.

## Localization & settings

The UI is localized with Flutter's standard `gen_l10n` (ARB), not any third-party
package — the generic, store-portable choice.

- **Catalogues:** [lib/l10n/app_en.arb](lib/l10n/app_en.arb) is the **template**
  (its keys + `@`-metadata define the API); [lib/l10n/app_ru.arb](lib/l10n/app_ru.arb)
  is the translation. Config in [l10n.yaml](l10n.yaml); `generate: true` in
  pubspec regenerates `AppLocalizations` on build (the generated
  `lib/l10n/app_localizations*.dart` are gitignored). Supported locales: **ru, en**.
- **Golden rule — the ru values are byte-identical to the old hardcoded strings.**
  That is what lets the existing widget tests and goldens keep passing; the l10n
  change is provably behaviour-preserving. Keep it that way. Add every new key to
  **both** arb files — `test/l10n_test.dart` fails on a key-set mismatch (gen_l10n
  silently fills a missing translation from the template otherwise).
- **Using strings:** `AppLocalizations.of(context)` (non-null). Enum/code → label
  mappings (fasting degrees, theme modes, language option codes) live in
  [lib/l10n/labels.dart](lib/l10n/labels.dart), not inline. Dates go through
  [lib/util/app_date.dart](lib/util/app_date.dart) (`AppDate.of(context)`), which
  delegates to `RuDate` for ru (identical output) and adds English.
- **Three language axes** (separately editable, but the interface leads):
  - *Interface* — a real `Locale` driving `MaterialApp.locale`, from
    `SettingsController.interfaceLanguage` (`system`/`ru`/`en`; `system` → null).
    Changing it **preselects** the prayers + Bible languages that match, from the
    generic `SettingsController.contentDefaults` table (`ru` → civil prayers +
    Synodal; `en` → Jordanville prayers + Brenton/KJV; `system` resolves the device locale,
    Russian fallback). Only on an actual change (never at load, so a persisted
    choice survives a restart, and a no-op re-select never clobbers a manual
    override); each axis stays independently editable afterwards.
  - *Prayers* — the **default** the Молитвослов opens in; the in-screen translate
    toggle is a **transient** per-visit override that never writes back.
  - *Bible* — the translation the Библия screen reads: `synodal` (Russian, tables
    `bible`/`bible_book`), `brenton_kjv` (the English default: Brenton's
    Septuagint Old Testament + the King James New Testament, both public domain,
    tables `bible_bk`/`bible_book_bk`, db v129 — see *The Brenton/KJV Bible*
    below) or `web` (the public-domain World English Bible with
    Deuterocanon, tables `bible_en`/`bible_book_en`). `Repository.bible*` take a
    `translation` and pick the table pair; the reader shows a per-translation
    info panel (source/licence/note via `bibleSource`) and — since the two are
    arranged to line up **1:1** — a **transient** per-book translation switch
    (like the prayer reader): [lib/screens/bible_screen.dart](lib/screens/bible_screen.dart)
    holds the loaded chapters and re-fetches the other translation for the same
    `(bookId, chapterId)`; `bibleTranslationsForBook` gates the button so it hides
    on the two English-only books. The WEB carries the Orthodox canon (Greek
    Esther & Daniel, Psalm 151, the deuterocanon) and is **reordered to the
    Russian Synodal book order so each WEB book shares its Synodal `_id`** (db
    v128): the Slavonic order (Catholic Epistles before St Paul), the Letter of
    Jeremiah split out of Baruch as its own book, and the two books the Synodal
    lacks (Prayer of Manasseh, 4 Maccabees) given ids 78 and 79 after Revelation.
    The book list does not show them there: `bibleBooks` lists the Prayer of
    Manasseh after 2 Chronicles (the Synodal prints it at the end of 2 Chronicles
    36) and 4 Maccabees after 3 Maccabees (`_bibleListedAfter`). Its
    **Psalter is renumbered from Masoretic to the Septuagint/Orthodox numbering**
    (Miserere = Ps 50, matching the Synodal; four seams merge/split — LXX 9 = MT
    9+10, LXX 113 = MT 114+115, MT 116 → LXX 114+115, MT 147 → LXX 146+147). The
    per-psalm renumbering **disclosure lives only in the info-panel note**, not in
    the chapter body (db v128 removed the inline notes). The rest of the OT keeps
    the translation's own numbering.
  Day/night still lives in `ThemeController`; language in
  [lib/settings_controller.dart](lib/settings_controller.dart). Both are persisted,
  fail-soft singletons; `MaterialApp` listens to both.
- **Reading-area preferences (font size + line spacing).** `SettingsController`
  also carries two persisted, fail-soft doubles — `readerFontScale` (default 1.0,
  clamped 0.8–1.6) and `readerLineHeight` (default 1.4, clamped 1.1–2.2) — that
  every **reader** (the prayer/saint-life [detail_screen] and the Bible reader)
  honours: the body font is `base × kContentFontScale × readerFontScale` and the
  line height is `readerLineHeight`
  ([lib/widgets/html_view.dart](lib/widgets/html_view.dart) gained a `lineHeight`
  param, defaulting to 1.4 so every other `HtmlView` use is unchanged). The reader
  screens wrap the `HtmlView` in a `ListenableBuilder` on the controller, so a
  change shows live — both from the Settings screen (reflected on return) and from
  the in-reader sheet (the text behind it redraws as the sliders move). There is
  **no per-view A−/A+ any more**; the size is the single persisted setting.
  The controls live in
  [lib/widgets/reader_settings.dart](lib/widgets/reader_settings.dart) —
  `SettingSlider` (the labelled slider row), `ReaderSettingsControls` (the two
  sliders + a **reset-to-defaults** button, disabled while
  `readerSettingsAreDefault`), and `showReaderSettingsSheet` (a modal bottom sheet
  with a light scrim so the reader text stays legible above it). Reused two ways:
  a **READING** section in
  [lib/screens/settings_screen.dart](lib/screens/settings_screen.dart) (with a
  live preview paragraph above the controls), and the reader app bar's **gear**
  button (`Icons.tune`) which opens the sheet — sitting beside a **day/night
  toggle** (`DayNightButton`) where the A−/A+ pair used to be. The fixed
  `kContentFontScale` calibration in [lib/theme.dart](lib/theme.dart) is the
  baseline (also applied to the browse lists); the setting multiplies on top.
  Guarded by `test/settings_controller_test.dart`, `test/settings_screen_test.dart`,
  `test/detail_screen_prayer_test.dart` (gear opens the sheet, reset works) and
  `test/bible_test.dart`.
- **Screen-timeout override.** A **SCREEN** section on the Settings screen (after
  READING) carries one slider — "Keep screen on" / «Не гасить экран» — that
  overrides a shorter system dim/sleep timeout while the app is in use.
  `SettingsController.screenTimeoutMinutes` is a persisted, fail-soft int, 0..5,
  **0 = follow the system** (no override). It is **Settings-only** — deliberately
  *not* in the in-reader gear sheet (which reuses `ReaderSettingsControls`), since
  it is a device behaviour, not a per-read typographic preference.
  [lib/widgets/screen_wake.dart](lib/widgets/screen_wake.dart) (`ScreenAwake`,
  wrapping the whole app in `MaterialApp.builder`) applies it via **`wakelock_plus`**:
  for a non-zero setting it holds the wakelock and re-arms an N-minute timer on
  every pointer event anywhere in the app, releasing it when the timer elapses or
  the app is backgrounded (and re-arming on resume). The platform toggle is
  injected (`WakelockToggle`) so tests never touch the plugin channel. Guarded by
  `test/screen_wake_test.dart` (arm/release/re-arm/lifecycle),
  `test/settings_controller_test.dart` and `test/settings_screen_test.dart`.
- **First-run language chooser.** On the very first launch — and only then — the
  calendar loads and [lib/screens/onboarding_screen.dart](lib/screens/onboarding_screen.dart)
  rides on top of it as a **dismissible modal** (`showOnboardingDialog`) that lets
  the reader pick the three languages, defaults pre-filled (picking an interface
  language live-relocalises the modal and preselects the matching prayers + Bible
  via the same `setInterfaceLanguage` path). A modal over the real app rather than
  a full screen, so a reader who does not understand it can just close it — the ✕,
  the scrim, Esc or **Начать / Get started** all dismiss it onto the calendar. It
  is recorded as complete the **moment it is shown** (`completeOnboarding` sets the
  persisted `onboarding_complete` boolean *before* the dialog is displayed), so it
  appears **at most once ever**: dismissing it, or simply restarting the app,
  leaves it done. It only returns if the store is wiped (a reinstall, or cleared
  app data). The bootstrap's `_FirstRunGate` in
  [lib/main.dart](lib/main.dart) only decides *whether* to show it, gating on
  `SettingsController.needsOnboarding` in a post-frame callback. `OnboardingView`
  is the chooser content (reused inside the dialog). Guarded by
  `test/onboarding_screen_test.dart` and the controller tests.
- **Favorites & Bible reading history (per-device user data).** Bundled content
  is read-only, so the user's bookmarks and history live in
  [lib/user_data_controller.dart](lib/user_data_controller.dart) — a persisted,
  fail-soft `ChangeNotifier` singleton (JSON in `SharedPreferences`, loaded at
  bootstrap alongside the others), structured like `SettingsController`. It holds
  three lists: **prayer favorites** (by the universal `(kind, uid)`, with a
  name+lang snapshot for the list label), **Bible favorites** (by
  `(translation, bookId, chapterId)`), and **Bible history** — the last
  `historyLimit` (20) chapters opened, newest-first, deduped, each carrying its
  scroll offset. **Consecutive reading collapses:** `recordBibleOpen` replaces the
  head in place (rather than pushing a new row) when the newly-opened chapter
  directly continues it — same translation and book, one chapter apart in either
  direction — so paging 1→2→3→4 leaves a single row showing the latest chapter,
  while a jump starts a fresh row. Surfaced as:
  - *Prayers* ([lib/screens/prayers_screen.dart](lib/screens/prayers_screen.dart)):
    a **bookmark toggle on every prayer** (list-row trailing, and in the reader
    [lib/screens/detail_screen.dart](lib/screens/detail_screen.dart) app bar), and
    a **bookmarks button in the app bar between search and the language button**
    that opens `PrayerFavoritesScreen` (upstream had a Favorites *tab*; this is an
    icon instead). The favorites list resolves each prayer by uid in the reader's
    current language.
  - *Bible* ([lib/screens/bible_screen.dart](lib/screens/bible_screen.dart)): the
    reader carries a **bookmark toggle** and **records each opened chapter into
    the history** (with its scroll position, restored on reopen). The books screen
    carries a **three-button bar — Continue / Recent / Favorites**: *Continue*
    (`bibleContinue`, the most recent chapter) reopens it at its saved scroll;
    *Recent* opens `BibleHistoryScreen` (the last 20); *Favorites* opens
    `BibleFavoritesScreen`. `openBibleChapter` loads a stored `BibleMark`'s book,
    finds the chapter and pushes the reader at the saved offset.
  Every list (favorites and history) lets you **remove any entry** in place, and
  the history screen clears all. Recording notifies from a **post-frame callback**
  (not `initState`) so it never fires during a build with a live `ListenableBuilder`.
  Guarded by `test/user_data_controller_test.dart` (the list logic — order, dedup,
  cap, scroll, persistence), `test/bible_test.dart` (reader records + toggles) and
  `test/prayer_favorites_test.dart` (bookmark → list → remove).
- **Content translation (RU is the global fallback).** UI *chrome* lives in the
  ARB; bundled *content* authored in Russian (the hardcoded feast and remembrance
  names) is translated through
  [lib/l10n/content_l10n.dart](lib/l10n/content_l10n.dart) — `ContentL10n.of(context).tr(ru)`,
  keyed by the Russian source string, returning the Russian itself when no
  translation exists. So a partially-translated language, or DB content with no
  translation at all, degrades to Russian rather than to a blank. The English
  feast/remembrance names follow ROCOR / Jordanville (Slavic-tradition) usage
  ("Theophany", "the Meeting of the Lord", "the Exaltation of the Cross"). Adding
  a language is one map in `_byLanguage`. `test/content_l10n_test.dart` guards it —
  including that the feast and remembrance screens render **no Cyrillic** in
  English mode.
- **Saints' lives and icon histories are translated per entry (db v130+).**
  Rules, file format and the English style guide: [docs/translation/](docs/translation/README.md)
  (`EN_TRANSLATION.md` for English). The Russian stays in `description_holiday`;
  translations are rows of **`description_holiday_l10n` (`_id, lang`, the same text
  columns, `src_*` provenance, `ru_sha1`)**, so a new language is new rows, never a
  schema change. Their source of truth is one file per entry per language,
  `content/l10n/description_holiday/<lang>/<id>.txt`, built into the DB by
  `tool/content_l10n/content_l10n.py build` (then bump `_dbVersion`); `check`
  enforces paragraph/line alignment with the Russian, the tags, no Cyrillic, and the
  language's forbidden forms. `Repository.holidayDescription(id, lang:)` falls back
  to Russian per entry; the router opens a life in the interface language; the
  reader shows a translated life's credits behind the **info** button and offers
  the language switch (`DetailScreen.lifeId`); the Menologion list and search show
  translated names (Russian search still works). No ROCOR or OCA English lives can
  be bundled (searched 2026-12-18, see the guide), so the English entries are
  complete translations of the Russian. **First set: the 408 entries linked from
  September.** Guarded by `test/description_l10n_test.dart` and
  `test/detail_screen_life_test.dart`.
- **Validated corrections of the Russian source (db v130+).** Plain mistakes found while translating
  (a one-letter slip in a name, a wrong year or century) are checked against ROCOR, the OCA, the
  Russian Church (pravenc.ru, patriarchia.ru) and Wikipedia; confirmed ones live in
  `content/corrections/description_holiday.json` (find/replace, a note per language, sources). The
  tool applies them to the Russian rows on every run (idempotent) and writes `content_corrections
  (tbl, _id, lang, note)`; the reader appends the note in the reader's language to the info panel.
  The translations are corrected the same way and `rehash`ed. 68 corrections in 50 September entries.
- **The day-view daily commemorations are translated in the DB (db v113–v125,
  now complete for the whole year).** The *fixed* (year-independent) commemoration
  lists — `ru_great_holiday`, `ru_big_holiday`, `ru_holiday`, `ru_icon_holiday` in
  `data_calendar`, keyed by (month, day) so they recur every year — carry English
  siblings `en_great_holiday` / `en_big_holiday` / `en_holiday` /
  `en_icon_holiday`, **populated for all 366 days (Sept–Aug, every month)**.
  `Repository.dayInfo(date, {lang})` picks the `en_*` cell when the interface is
  English and **falls back to the `ru_*` cell per cell** when it is empty, so the
  calendar can be translated day-by-day without ever going blank; the home day
  view passes `Localizations.localeOf(context).languageCode`. Saint/feast names
  follow **ROCOR usage first** (OCA where ROCOR has no rendering; on any
  ROCOR/OCA split, ROCOR wins — e.g. "Shushanik", not OCA "Susanna"). The
  translation **preserves the list markup and every `activity-run://…?id=N`
  saint-life link id** (only the visible text changes; the linked lives are still
  Russian — the existing seam). Names are facts, not copyrightable. This was a
  research-driven, month-by-month effort (ROCOR/OCA lookups per saint, a second
  faithfulness review pass per month) — **now complete for the whole year**. Still
  Russian (separate, untranslated axes): the *readings* (`gr{year}`) and the
  saint-life pages the commemoration links open. **The week label + tone and the
  fast (`r`/`p`) DO render in English** — since they are computed by
  [lib/calendar/movable_calendar.dart](lib/calendar/movable_calendar.dart),
  `weekLabel(date, lang:'en')` renders the same structured cycle in ROCOR usage
  ("15th Sunday after Pentecost. Tone 6", "Great and Holy Friday", "Sunday of All
  Saints of Russia") and `translateFast` renders the fast, keeping the stored
  meal degree ("Apostles' Fast (fish)", "No fast (abstinence from meat)").
  `Repository.dayInfo` computes the English week for every year and translates the
  effective (stored or computed) Russian fast; the wording matches the feast names
  in `content_l10n.dart` and is reviewed against ROCOR/OCA.
  `test/day_view_test.dart` guards the language switch, the id preservation, the
  per-cell fallback, and the full-year English coverage;
  `test/movable_calendar_test.dart` guards the English rendering.
- **Prayers are keyed by a universal UUID; sections are universal + localized
  (db v107+).** Every prayer table `prayers_{lang}_{kind}` has the columns
  `uid, section_uid, sort, name_prayers, text_prayers, src_*`. The **`uid` is a
  deterministic UUIDv5 generated on the Russian (Civil) etalon and reused by
  every language** for the same prayer, so `WHERE uid = ?` maps a prayer across
  ru/cs/en (and any future language). Sections likewise carry a universal
  `section_uid`, with names localized in `prayer_sections`
  (`section_uid, kind, lang, name, sort`) — one row per language a section
  appears in, so each language shows its **own** section names (`prayerGroups`
  reads it, filtered to the requested language, so a partial language shows only
  the sections it has). The old integer `_id` / `id2` and the `prayers_*_*_group`
  tables are **gone**; the ~1150 in-content `id_prayer=` / `id_akafist=` links
  were rewritten from integers to uids, and the router (`prayerByUid`) resolves
  them in the reader's chosen prayers language, falling back to Russian. UUIDs are
  **deterministic** (uuid5) and the scheme is committed in
  [tool/prayer_uids.py](tool/prayer_uids.py) — namespace
  `uuid5(NAMESPACE_DNS, "prayers.orthodoxway.vandengrid")`, names
  `prayer:{kind}:{etalon_id}` / `section:{kind}:{etalon_group_id}`, where
  `etalon_id` is the Russian prayer's old integer id, preserved as its `sort`
  column. **The uids are permanent:** on a data refresh, keep the existing uids
  and only mint new ones with that tool — regenerating with a different key breaks
  every in-content link and the cross-language mapping. The CS↔RU and EN↔RU
  mapping records are kept by the maintainers (not in this repository).
- **English is a partial set — "show only what's available".** `EN - Orloff/Hapgood/WEB`
  (`prayersOptions` has `en`) shows **only** the prayers we have in
  **public-domain** English — no Russian fallback in the list; the tree collapses
  to the sections that contain an English prayer. Each English row keeps its
  `src_*` provenance (surfaced as a reader source line via `NamedRow.raw` /
  `_prayerRow`); the info panel shows it per-prayer, so two English prayers can
  cite different sources. The text is the Slavic recension in Thee/Thou English;
  **never machine-translate liturgical text.** The Jordanville/ROCOR prayer
  book is copyrighted and its "open" copies online are invalid relicensings —
  never bundle those. It appears only as the separate `EN - Jordanville` set
  (below), from a parish's own texts used with its permission. Public-domain
  sources of this `en` set:
  - **Isabel Hapgood, *Service Book* (1906):** the common prayers — Creed,
    Lord's Prayer, "O Heavenly King", St Ephraim.
  - **The World English Bible (public domain, ebible.org):** the "Selected
    Psalms" section (Ps 26, 50, 90) and the morning rule's Psalm 50 (db v127).
    These replaced the earlier Hapgood Psalm 50 (Coverdale/Masoretic — a
    different textual tradition than the LXX etalon); the WEB psalms use the
    Septuagint numbering (Ps 26/50/90 = the WEB's own Masoretic 27/51/91) and
    each `src_note` discloses the source and the numbering.
  - **Nicolas Orloff, *Horologion* (1897):** the **morning & evening rules**
    (etalon `pr` sort 1 & 2, section "Prayer Rules") — the private rule with the
    prayers of Ss Macarius, Basil, Antioch, John Chrysostom, the Guardian Angel
    and the Theotokos — plus the **daily services** (section "Liturgical Services":
    the Six Psalms; the First/Third/Sixth/Ninth Hours; the Typika; and the four
    ordinaries — Matins, Vespers, Great Compline and the Daily Midnight Office;
    etalon `pr` sort 15/291/293/295/298/297 and 290/300/301/287). Orloff's 1897
    **imperial commemorations are rendered in modern-neutral form** — the *only*
    change we make: the Romanov names inserted into the litanies/troparia (the
    Emperor, Empress, Heir, Reigning House) → "Orthodox Christians" / "our country,
    its authorities and armed forces", the imperial name-lists dropped. Everything
    else is faithful and verbatim — psalms in Orloff's own Thee/Thou diction; the
    Psalter's own biblical "king(s)" (Ps 19/20/148/149), general hymnography, and
    ecclesiastical refs (the Governing Synod, bishops) are **kept unchanged** (no
    derivative rewriting). Where Orloff cross-refs a text printed elsewhere (e.g.
    the Third Hour's Ps 50, the Typika's Creed) the reader keeps the incipit, not
    the full text — never pasted in. Orloff's morning selection is shorter than
    the modern Russian rule; two prayers it omits — the **Symbol of Faith** and
    **St Basil the Great's sixth prayer** — were **supplied into the morning rule
    (sort 1) verbatim from Orloff's own Midnight Office**, placed in the Russian
    order, so the reader gets a complete rule in a single translator's voice; the
    row's `src_note` discloses it (db v112). The other rule prayers the Russian
    book has but Orloff never translated (morning Theotokos-7/Jesus-8, evening
    prayers 3/4/6/8/9, the Damascene, the short Cross prayer, the daily
    confession) stay absent — no faithful PD source — and the 20th-c. Optina
    Elders' prayer is not public domain at all. **Every edited prayer declares
    its edit** via the `src_note` column, shown in the reader info panel (see
    below). Verified against the source. What Orloff's Horologion lacks
    stays Russian-only: the
    All-Night Vigil as one rite, the three Liturgies, the four inter-hours
    (междочасия), the Passion Gospels, home-Vespers.
  - **Nicolas Orloff, *Octoechos* (1898):** the **resurrectional troparia &
    kontakia of the eight tones** (etalon `pr` sort 406, section "Common Troparia
    and Kontakia") — verbatim, no imperial content.
  - **Nicolas Orloff, *General Menaion* (1899):** the **common troparion,
    kontakion and magnification for 24 saint-categories** (also section "Common
    Troparia and Kontakia"): the Theotokos-feast common, the Bodiless Powers, Holy
    Fathers, Prophet/Apostle(s), Hierarch(s), Martyr(s)/Woman Martyr(s),
    Hieromartyr(s), Venerable-Martyr(s), Venerable man/woman/men/women, a
    Confessor, the Unmercenaries, a Fool-for-Christ. All verbatim (no imperial
    content — the imperial petitions in the source are only in stichera/canon,
    which are not part of the trop/cont/magnification units transcribed). The 10
    **20th-century New-Martyr/Confessor** categories (`XX века`) cannot come from a
    1899 book and stay Russian-only; ru_id 406 (resurrectional) comes from the
    Octoechos above, and ru_id 407 (daily troparia by weekday) is not yet sourced.
    Melody-model podoben cues ("Similar to: …") and performance counts are dropped
    across all batches, matching the Russian etalon. The full daily cycle + these
    commons is the English set as far as the PD Orloff/Hapgood corpus reaches;
    anything not listed here is still Russian-only.
- **`EN - Jordanville` — a second English prayer set (db v129).** Option code
  `jv`, tables `prayers_jv_pr` / `prayers_jv_ak`, `prayer_sections` rows with
  `lang = 'jv'`; a partial set like `en` (only its own sections show). The texts
  are the English of the Jordanville prayer book as published in the library of
  **St. Mary of Egypt Orthodox Church (ROCOR), Roswell, Georgia**
  (<https://www.stmaryofegypt.org/library>): *Morning Prayers*, *Evening
  Prayers* (the parish's edited version) and the booklet *Preparing for Holy
  Communion* (2014, published with the blessing of Metropolitan Hilarion). They
  are **used with permission**; each row's source line cites the parish website
  and says so — `src_license` is the literal "Used with permission", no licence
  is named. Each text sits on its **Russian etalon uid** and follows the Russian
  order: morning → `Молитвы утренние` (the closing prayers and the Optina
  prayer moved before the commemoration, as in the Russian book), evening →
  `Молитвы на сон грядущим`, the preparation order → `Последование ко
  Святому Причащению`, the thanksgiving → `Благодарственные молитвы по
  Причащении`, and the booklet's two akathists → `Акафист Иисусу Сладчайшему` /
  `Акафист Пресвятой Богородице` (`ak`). **Every difference from the Russian
  at the level of whole prayers is disclosed in that row's `src_note`, never
  filled in** (smaller rubric differences — a bow count, a closing
  exhortation — are not itemised) — prayers the
  parish edition omits (evening: the bedtime prayers, St Peter of the Studium,
  and more; morning: five commemoration petitions and the short prayers for the
  living/departed; the Jesus akathist: three salutations; both akathists: the
  closing prayers), what it adds (the Church petition, the St James Liturgy
  troparia), and the missing Paschal substitutions. The booklet's **three
  canons** are the parish's own trio — the Supplicatory Canon to our Lord Jesus
  Christ (the Russian book's `Канон умилительный ко Господу нашему Иисусу
  Христу`), the Paraklesis and the Guardian Angel canon — not the Russian set's
  `Три канона` (whose first canon is the Canon of Repentance), so they are a
  **new prayer with a fresh uid**,
  `prayer_uids.new_prayer_uid('pr', 'jv:three-canons-sweetest-jesus')`, at
  `sort` 9 in the communion section. The rows are built from the PDFs by a
  one-off pipeline, not checked in (styled-text extraction → paragraphs → texts located by
  their first/last words, an explicit typo-correction table with expected
  counts, word-for-word-verified paragraph splits, the app's
  red-heading/red-rubric HTML); the PDFs' page-navigation rubrics ("continue on
  page …") are dropped. Guarded by `test/jordanville_prayers_test.dart`, which
  pins each text's full heading inventory and checks the body under key
  headings.
- **The Brenton/KJV Bible (`brenton_kjv`, db v129).** Built by
  [tool/import_bible_brenton_kjv.py](tool/import_bible_brenton_kjv.py) from
  eBible.org's public-domain USFM (`eng-Brenton`, `eng-kjv`): Brenton's
  Septuagint (1844) for the Old Testament — whose 1851 Apocrypha (Tobit,
  Judith, Wisdom, Sirach, Baruch, 1–2 Maccabees, 1 Esdras, Susanna, Bel) is the
  **KJV's text**, so the UK Crown caveat covers those books too — and the KJV
  (1769 text) for the New Testament and for 2 Esdras, which the Septuagint
  lacks. Laid onto the **Synodal book ids and chapter division** so the reader's
  translation switch (which pairs chapters by position) and the calendar
  readings (which cite Synodal references) work: Esdras B → Ezra 1–10 +
  Nehemiah 1–13; Susanna/Bel → Daniel 13/14; Joel and Malachi re-divided
  (Malachi 4:4–6 **by content** — the Septuagint puts "Remember the law of
  Moses" last); Proverbs 30 and 31:1–9 moved out of the Septuagint's chapter 24;
  3 Kingdoms 20/21 in the Synodal order; Romans 16:25–27 → 14:24–26 (as the
  Synodal and the WEB arrangement have it). Plain chapter-break shifts are
  re-divided by `BOUNDARY_SHIFTS`: the *size* of each shift is derived from the
  Synodal's own verse counts and applied only when both sides of the boundary
  agree (a pure shift) — otherwise the importer refuses and reports it
  (Nehemiah 3/4, Isaiah 63/64 and the Sirach 30–36 reorder are refused and
  stay in the Septuagint form, disclosed). KJV heading paragraphs (the
  epistles' "Written to the Romans from Corinthus…") are dropped; Sirach's
  prologue is labelled "Prologue 1–8". Psalm titles are numbered verses, as in
  the Synodal. Translator-supplied words (`\add`) are `<i>`. Every arrangement
  is disclosed in `bibleSource('brenton_kjv').note`. Guarded by
  `test/bible_brenton_kjv_test.dart`, which resolves **every** calendar reading
  in both calendar tables and requires the same verse list as the Synodal,
  except a pinned list of the genuine Septuagint plusses/minuses (Proverbs) and
  three verse splits — a drifting seam fails it.
- **Church Slavonic maps to the etalon uids and re-groups to match Russian.** CS
  is a 77-prayer subset (59 + 18) with its own upstream numbering; each CS prayer
  was matched to its Russian counterpart (transliteration-assisted fuzzy match,
  hand-corrected, verified, 1:1 with no duplicates; the mapping record is kept
  by the maintainers) and carries that etalon uid. Each CS prayer sits in the
  `section_uid` of its **Russian counterpart's** section, so CS shows the same
  tree as Russian (a subset, in the same order — e.g. "Три канона" under
  *Подготовка ко Причащению*, not CS's upstream *Молитвенные правила*). Section
  labels use the CS group-table name where a CS group corresponds to that RU
  section, else the Russian name (a couple of sections CS never named separately,
  e.g. *трапезы* and *о болящих*).
- **Adding a variant or language** (a second `EN - …`, a `BG - …`) is a new option
  code + its own `prayers_<code>_*` table (rows carrying the etalon `uid` where a
  prayer maps, fresh uids for genuinely new ones) + `prayer_sections` rows + a
  `prayersLanguageLabel` case; the `TAG - Name` markers already carry several
  options per language and the schema is uniform. `test/en_prayers_test.dart`
  guards the uid mapping + partial behaviour; `test/router_test.dart` guards uid
  link resolution.
- **The prayer reader has an info + language button.** When
  [lib/screens/detail_screen.dart](lib/screens/detail_screen.dart) opens on a
  prayer (a `prayerUid`/`prayerKind` is passed), the app bar shows, before the
  day/night toggle and reading-settings gear: an **info** button (source + licence, from
  [lib/data/content_source.dart](lib/data/content_source.dart) — the English rows'
  `src_*`, else the upstream Apache-2.0 app) and a **language** button offering the
  languages that prayer exists in (`Repository.prayerLanguages`). When a row was
  modified from its source it also carries an **editorial note** (`src_note`,
  surfaced as `ContentSource.note`) — the English services whose 1897 imperial
  commemorations were made modern-neutral each say so in the info panel, so the
  edit is disclosed to the reader; verbatim rows have no note. The language
  switch is **transient** — it re-fetches by uid for this view only (via
  `prayerByUid`) and never touches the persisted default or the list; leaving the
  reader resets it. `test/detail_screen_prayer_test.dart` guards both. Non-prayer
  readers (saints' lives, etc.) pass no prayer context and keep the plain
  bottom-of-page `sourceLink`.
- **Church Slavonic font:** Ponomar Unicode (SIL OFL 1.1), bundled at
  `assets/fonts/PonomarUnicode.otf`. Applied in
  [lib/widgets/html_view.dart](lib/widgets/html_view.dart) for `churchSlavonic`
  bodies and to cs titles in the prayers screen.
- **Interface and text font:** Roboto 3.016 (SIL OFL 1.1; the Android static set
  of `googlefonts/roboto-3-classic`, unmodified: Regular, Italic, Medium, Medium
  Italic, Bold, Bold Italic) under `assets/fonts/`, set as `fontFamily: 'Roboto'`
  in [lib/theme.dart](lib/theme.dart). Bundled so the app looks the same on every
  platform; without it Windows draws Segoe UI and Apple platforms San Francisco,
  and the store screenshots (made on Windows) could not match a phone. Its OFL is
  `assets/fonts/Roboto-OFL.txt`, registered beside Ponomar's and listed in
  THIRD-PARTY-LICENSES.txt.
- **Text is 15% larger on iPhones**
  ([lib/widgets/phone_text_scale.dart](lib/widgets/phone_text_scale.dart),
  `kIPhoneTextScale`). Font sizes are logical units, and an iPhone's point is
  physically smaller than an Android phone's dp (~153 pt/in on an iPhone 15 or
  Pro Max against ~133 dp/in on a Galaxy S23 Ultra), so the same text was
  visibly smaller on an iPhone. The scale multiplies the user's own text-size
  setting; iPads (~132 pt/in), Android and desktop are untouched, and only text
  grows, not icons or spacing. Guarded by `test/phone_text_scale_test.dart`.
- **Church Slavonic is stored as Unicode (db v105+).** Upstream ships the cs
  prayer text in the *legacy Canonic (UCS) font encoding* — glyphs hacked onto
  ASCII/digits/`™` (e.g. `Мlтвы ќтрєнніz`), which only render in that specific
  font. That was the real bug: a Unicode face (Ponomar) draws those codepoints
  literally. The four `prayers_cs_*` tables were transcoded to Unicode Church
  Slavonic with the **UCS→Unicode** table from `typiconman/Perl-Lingua-CU`
  (`ucsequivs`, by Aleksandr Andreev — same author as Ponomar), HTML-tag-safe,
  verified complete (zero unmapped legacy chars) with every non-cs table proven
  byte-identical. **A future re-import of upstream cs data will be
  legacy-encoded again and must be re-run through the same `ucsequivs`
  conversion** before it will render. `molitvы`-style modern-Russian queries no longer match cs
  (it's `Мл҃твы` now); search cs in its own orthography. The OFL ships as an asset and registers via `LicenseRegistry`
  (`registerBundledLicenses` in `main.dart`), together with the upstream
  content's Apache License 2.0 ([LICENSES/Apache-2.0.txt](LICENSES/Apache-2.0.txt))
  and [THIRD-PARTY-LICENSES.txt](THIRD-PARTY-LICENSES.txt), which lists all
  bundled third-party assets; Flutter's license page shows them beside the
  package licences and opens from О программе → Лицензии (the version there and
  on the About screen is read from the installed package by
  [lib/util/app_version.dart](lib/util/app_version.dart)). Only redistribution-clear
  fonts get bundled (the upstream Canonic/Triodion/Orthodox faces were dropped —
  unused, unconfirmed licence).
- **Tests that pump an l10n widget** must supply the delegates + an explicit
  `locale: const Locale('ru')` (the CI host is en_US) — use the helpers in
  [test/support/l10n.dart](test/support/l10n.dart).

## App icon

The mark is the app's own **eight-pointed Orthodox cross** — a **black cross on
white** — reusing the exact fractional geometry from
[lib/widgets/orthodox_cross.dart](lib/widgets/orthodox_cross.dart) so the launcher
icon matches the in-app cross. Regenerating it is a one-off Pillow script (**not
checked in**): it renders the cross at 4× and
downsamples (LANCZOS) into every size/format each platform needs, with the right
**alpha convention per platform**:

| Variant | Look | Used for |
|---|---|---|
| **opaque** | black cross on a full-bleed **solid-white square** | all iOS icons; Android legacy `mipmap-*/ic_launcher.png`; web `icons/Icon-maskable-{192,512}.png` |
| **tile** | black cross on a **white rounded square**, only the corners transparent | web `favicon.png` + `icons/Icon-{192,512}.png`; `windows/runner/resources/app_icon.ico` (16–256) |
| **round** | black cross on a **white circle**, transparent outside | Android `mipmap-*/ic_launcher_round.png` (legacy round) |
| **foreground** | bare black cross on **full transparency** (no white) | Android adaptive `mipmap-*/ic_launcher_foreground.png` |

Why the tile (not a bare cross on alpha) for the transparent destinations: a
black cross on a transparent canvas disappears on a dark backdrop and a white one
on a light backdrop, so the icon stays a self-contained black-and-white object and
transparency only rounds off its corners. Android adaptive is the one exception —
there the white is a separate **background layer**
(`values/ic_launcher_background.xml` = `#FFFFFF`, wired by
`mipmap-anydpi-v26/ic_launcher.xml` + `ic_launcher_round.xml`) and the foreground
is the bare cross, scaled to sit inside the **66% safe circle** so no launcher
mask clips it (verified: farthest cross pixel ≈ 88% of the safe radius). Two
platform gotchas the script honours: the iOS **1024** marketing icon is flattened
to **RGB with no alpha** (Apple rejects an alpha channel), and `AndroidManifest.xml`
declares both `android:icon` and `android:roundIcon`. The web `manifest.json`
`background_color`/`theme_color` are white to match. Verified (per-platform
sizes, alpha channels, the adaptive safe zone, and no cross touching an edge).

**Windows package logo (MSIX: Start menu, taskbar, Store tiles).** The `msix`
tool generates these from `msix_config.logo_path`, and by default it *trims* the
border matching the top-left pixel — on a white-cornered icon that cuts the whole
margin away and leaves the cross touching every edge. So `logo_path` points at
`windows/runner/resources/msix_logo.png`, the **tile** design of `app_icon.ico`
(corner radius 22.3%, fitted to the `.ico` pixel for pixel), generated by
[tool/store/make_msix_logo.py](tool/store/make_msix_logo.py), with
`trim_logo: false`. Check a local `dart run msix:create --store` by unzipping
`Images/` from the package.

## Daily feast/saint icons (home screen)

The day view shows one Orthodox icon per day — an **«Икона дня» / "Icon of the
day"** card, second, right after the saints-and-feasts card
([lib/screens/home_screen.dart](lib/screens/home_screen.dart), `_iconOfDay`):
the icon plus its name and provenance (author · era) in the interface language,
tapping opens a larger view.

- **Source & licence.** Faithful photos of **public-domain** Orthodox icons
  (Russian recension preferred, painted, mainstream, well-preserved) from
  **Wikimedia Commons**, PD/CC0 only. The sourcing method, the strict PD rule
  (PD-Art: a photo of a 2-D PD artwork carries no new copyright), and the
  per-file license verification records are kept by the maintainers (see
  [THIRD-PARTY-LICENSES.txt](THIRD-PARTY-LICENSES.txt)).
- **Assets.** `assets/icons/<id>.webp` (WebP with alpha, ~1 MB for the set),
  declared in `pubspec.yaml`.
- **Data.** [lib/data/daily_icons.dart](lib/data/daily_icons.dart) is
  **generated** from the sourcing manifest (`gen_dart.py`, a one-off script, not
  checked in) —
  `DailyIcon` (bilingual name/author/date + Commons source URL), `kDailyIcons`,
  `kFeastIconByMmdd`, `kSaintIconByActivityId`, `kTheotokosIconByActivityId`, and
  `iconForDay(month, day, {bigHoliday, iconHoliday, holiday})`. The three cells
  passed in are the **Russian source columns** (`DayInfo` carries
  `bigHolidayRu`/`holidayRu`/`iconHolidayRu` alongside the localized ones), so the
  language-independent activity ids match regardless of interface language.
- **Selection tiers** (keyed to the `data_calendar` holiday columns, in
  `iconForDay`): (0) a **movable Great Feast** today — Pascha, Palm Sunday,
  Ascension, Pentecost — which has no fixed date and lives in no column, so the
  home screen resolves it from `Pascha.movableGreatFeasts(year)` and passes its
  Paschalion name (`movableFeast`), matched in `kMovableFeastIconByName`; **it
  always wins** (the feast icon must show on the feast day); (1) a fixed **Great
  Feast** on the date; (1b) the day's **bold leading commemoration** — a curated
  saint OR Theotokos icon inside a `<b>…</b>` span in `big_holiday` (`_firstBoldIn`),
  which is the polyeleos/great feast even when an earlier plain entry precedes it
  (the transfer of St John of Rila's relics beats Prophet Joel; the Kazan icon and
  «Всех скорбящих Радость» win their days); (2) a **named saint** in
  `big_holiday`; (3) a **specific Theotokos icon** named in `icon_holiday`; (4)
  **any of the day's saints** in `holiday` — the long tail is sourced per-saint,
  so almost every day shows an actual saint; (5) the **monthly Menaion icon
  (Минея)** for that civil month — a 17th-c. canonical icon (TsAK set) depicting
  all the saints commemorated in that month (`kMenaionByMonth`, 12 icons) — used
  only for the handful of days whose individual saints have no public-domain icon.
  **The generic Synaxis of All Saints is no longer a fallback** (by design: it
  should show only on the day of All Saints, not on random days); its entry
  survives in `kDailyIcons` as an unreachable final safety net. **No category /
  class stand-ins** (an exact saint, else that month's Menaion, never a generic
  "a martyr" image). Every tier matches by the **language-independent
  `activity-run://…?id=N`** (`kSaintIconByActivityId`, `kTheotokosIconByActivityId`);
  the first match in document order wins. There is **no generic-Vladimir Theotokos
  step**. The per-saint set was sourced in bulk (see the pipeline below), preferring
  the **red-highlighted principal saints** of the day; sets are **additive** —
  adding a saint only upgrades a fallback day, none regresses.
- **Per-saint sourcing pipeline** (`source_saints.py`, sharded; one-off scripts, not checked in).
  For each day with no feast/great-saint/Theotokos icon, it tries the day's saints
  **red-highlighted principals first** (`<FONT COLOR=RED>` in the cell), searching
  Commons with the saint's **nominative** name (`pymorphy3` — the DB stores
  genitive; Commons search only matches nominative). It keeps a **painted colour
  icon** when one exists, else the exact saint's **engraving** (the 1903-1911
  *Жития святых* line-engraving set is near-complete), and rejects wrong-subject
  matches: generic-rank stems, HARD_BAD titles (buildings, maps, coins, medals,
  seals, reliquaries), reused files, **phone photos of displays** (EXIF
  `Orientation` 5-8 / camera model), and grayscale **photographs of people**
  (continuous-tone vs bimodal line-art discriminator). Names are the calendar's own
  commemoration text, **nominalised** (`Николай`, not `Николая`). Two **faithfulness
  review passes** (visual, every file) then removed the residual bad picks:
  first the **wrong-namesake / wrong-declension** matches (a common first name that
  resolved to the famous saint — John of Novgorod → John the Theologian; the
  apostle Lucius → St Lucy — see `fix_saints.py`, epithet-anchored re-source); then
  **photos, engraved/oil portraits, and Western/Catholic art** (an Orthodox,
  painted icon is required — `fix2.py`). Where a correct Orthodox icon exists it was
  swapped in and **visually verified**; where none does the entry is dropped.
  Because public-domain Orthodox icons do not exist for every obscure saint,
  coverage is **~92% of days with an exact correct saint icon** (~336/365); the
  rest (obscure early martyrs, most 20th-c. new-martyrs whose only images are
  photographs, Feb 29) show that **month's Menaion icon** rather than a wrong,
  non-Orthodox, or non-icon image. The 12 Menaion icons are sourced by
  `source_menaion.py` (one-off, not checked in). Legible single-figure B/W *Жития святых* (1903-11)
  line-engravings are kept as valid icons; a photo/painting/Western image never is.
  Widening the per-saint set further is manual, saint-by-saint.
- **Tap-to-view.** A calendar entry whose `descriptionholyactivityhost` id has a
  curated icon — a **Theotokos icon OR a saint** (`kTheotokosIconByActivityId ??
  kSaintIconByActivityId`) — opens the entry's **full DetailScreen** with the
  **icon shown at the top** (via
  `DetailScreen.headerImageAsset`/`headerCaption`/`headerSourceUrl`) — not a modal
  — so the reader gets the image and its description together
  ([lib/router.dart](lib/router.dart)). Uncurated links open their description
  plain. The home "Icon of the day" card opens the enlarged **`showIconDialog`**
  ([lib/widgets/icon_view.dart](lib/widgets/icon_view.dart)), which carries a
  **"Read more"** button (`iconReadMore`) that opens that saint/icon's detail
  page — the id comes from `activityIdForDay` (null on a feast day, so no button).
- **Source citation.** Every displayed icon (the home dialog and the detail
  header) cites its source and licence with a small, muted, tappable line —
  `iconSourceLine` — "Wikimedia Commons · Public domain" (localized), opening the
  Commons page. `DailyIcon` carries `sourceUrl` and `license` for it.
  Coverage: **14 fixed feasts + 4 movable feasts (Pascha, Palm Sunday, Ascension,
  Pentecost) + ~178 named saints + 55 Theotokos icons + 12 monthly
  Menaion icons** — together **~92% of days** (~336/365) show an exact, correct,
  Orthodox saint icon; the rest show that month's Menaion icon because no clean
  public-domain Orthodox icon of any of the day's saints exists. Icons are PD/CC0
  only and **Orthodox only** (no Western/Catholic art, no photographs) — modern-
  glorified saints appear only where a public-domain Orthodox icon exists (their
  historical photographs are not used).
- Guarded by `test/daily_icons_test.dart` (metadata completeness, every asset
  present, feast-map consistency, the tier logic).

## Releasing to the stores

Push a version tag `vX.Y.Z` and four workflows build and publish it:
[windows-store-release.yml](.github/workflows/windows-store-release.yml) (MSIX
→ Microsoft Store), [android-play-release.yml](.github/workflows/android-play-release.yml)
(App Bundle → Google Play) and [ios-app-store-release.yml](.github/workflows/ios-app-store-release.yml)
(iOS and macOS → App Store, via [ios/fastlane](ios/fastlane/Fastfile)) and
[web-pages-release.yml](.github/workflows/web-pages-release.yml) (web →
Cloudflare Pages, tradition.vandengrid.com). The store workflows also attach their
packages to the GitHub Release. They run in the GitHub environments
`windows-store`, `play-store`, `app-store` and `web`, created and filled
by [.github/init_gh.sh](.github/init_gh.sh) — real secret values are set there
at setup time, never committed.

- **Release notes first:** `release-notes/X.Y.Z/en-US.txt` (≤ 500 characters,
  plain text) in the same commit as the version; every workflow fails without
  it. See [release-notes/README.md](release-notes/README.md).
- **The first submission to each store is by hand**, from the package attached
  to the GitHub Release; only then flip that store's switch to `true`
  (`WINDOWS_STORE_LIVE`, `PLAY_STORE_LIVE`; `APP_STORE_CONNECT_READY` then
  `APP_STORE_LIVE`). Until then the workflows build and attach, and skip the
  store steps.
- Versions are stamped from the tag (the build number is the epoch second, so
  it only ever goes up). Flutter is pinned in the workflows to the version in
  `.fvmrc`.
- Android release signing reads the gitignored `android/key.properties` (CI
  restores it and the upload keystore from secrets); without it, release builds
  are debug-signed for local use. The MSIX identity in `pubspec.yaml`'s
  `msix_config` must match Partner Center's Product identity page.
- Web: `lib/data/database_platform_web.dart` writes the inflated database
  into the browser's IndexedDB (SQLite as WebAssembly, `sqflite_common_ffi_web`;
  `web/sqlite3.wasm` and `web/sqflite_sw.js` come from
  `dart run sqflite_common_ffi_web:setup`) on the first visit and after every
  `_dbVersion` bump. The Pages project has no Git connection; only the workflow
  deploys it.

## Store screenshots

`tool/store/make_store_screenshots.ps1 -ScreenshotToolDir <screenshot_maker>`
builds a release Windows app per (language, shot) with the demo `--dart-define`s
of [lib/util/demo.dart](lib/util/demo.dart) and captures it at every preset of
[tool/store/screenshot_specs.json](tool/store/screenshot_specs.json), filing
`store-screenshots/<platform>/<lang>/<n>-<shot>.png`. `-Platforms`, `-Languages`,
`-Shots` and `-Date` (default **2027-02-06**, St Xenia: a short saints list that
fits a phone screen) narrow a run. The day shot has every section collapsed
(`DEMO_EXPAND_READINGS=true` opens the readings).

- **Each preset is laid out as a real device.** A capture window has the store's
  pixel size but the monitor's scale, so the spec gives each preset its device's
  `logical_width` and `inset_top`/`inset_bottom`, passed to the build as
  `DEMO_WIDTHS`; [lib/widgets/demo_zoom.dart](lib/widgets/demo_zoom.dart) lays
  the UI out at that width with those insets and draws it at the pixel size.
  Portrait presets also get phone density and padded 48 dp tap targets (desktop
  defaults are compact and 40 dp). Inert outside demo builds.
- **Reference device:** a Galaxy S23 Ultra, 1080x2316 at 450 dpi = 384 dp wide,
  status bar 94 px, gesture bar 42 px (read with
  `adb shell dumpsys window | grep -E "type=(statusBars|navigationBars)"`). The
  Android shot is that screen exactly and matched a real-device screenshot to 96%
  of pixels. The iPhone shot is laid out 384 wide as well, so its text reads the
  same size; at the Pro Max's native 440 pt it looked much smaller. iPad 13 in.
  1032 pt; Windows the app's own 1000x900 window at 2x; Mac a Retina MacBook,
  1440 pt.
- **No upscaling.** Presets taller than the screen fail (`-NoUpscale`) instead of
  being captured small and stretched. Turn the 4K monitor to portrait for the
  Android, iPhone and iPad presets; Windows fits either way, Mac needs landscape.
  A Remote Desktop session replaces the monitors with one virtual screen that
  cannot rotate, so capture at the machine itself.
- Play accepts phone shots up to 2.3:1; only 9:16 shots count towards Play's
  recommendations. Apple and Microsoft keep their fixed slot sizes.

## Running the app (Windows) — use hot reload

Rebuilding release for every change costs ~50 s; hot reload costs ~1 s. `flutter
run` needs an interactive stdin, so feed it from a file that stays open:

```bash
: > "$SCRATCH/fr-stdin.txt"   # SCRATCH: any working folder outside the repo
tail -f "$SCRATCH/fr-stdin.txt" | fvm flutter run -d windows --debug > "$SCRATCH/fr-log.txt" 2>&1 &
```

Then `echo r >> "$SCRATCH/fr-stdin.txt"` reloads, `R` hot-restarts, `q` quits; read
`$SCRATCH/fr-log.txt` to confirm (`Reloaded N of M libraries`). Hot reload does
apply on Windows — including edits to theme colours and widget trees.

Release exe (no hot reload) is at
`build/windows/x64/runner/Release/orthodox_way.exe`.

To check a visual change from a script, render it through a golden/probe test
rather than screen-capturing the window: `CopyFromScreen` grabs whatever is on
top, and `SetForegroundWindow` is refused from a background process.

## Testing notes

- **Never `await` a repository/sqlite call inside a `testWidgets` body.** Widget
  tests run under a fake-async clock that never completes real I/O, so the await
  hangs until the 10-minute timeout and reports as "did not complete". Resolve
  the data in `setUpAll`, or use a plain `test()`, or wrap the pumping in
  `tester.runAsync`. Screens that hit the database also need `runAsync` +
  manual `pump()` loops rather than `pumpAndSettle()`.
- Real-data tests inflate `calendar.db.gz` into a temp dir via
  [test/support/test_database.dart](test/support/test_database.dart), which
  publishes with an atomic rename — `flutter test` runs files concurrently and
  they all want the same path.
- Golden tests register the SDK's Roboto and MaterialIcons; without them every
  glyph rasterises as an empty box. The Church Slavonic golden also loads Ponomar
  from assets via `TestFonts.loadAsset`, so its titla actually render.

## Tooling notes (Windows)

- No `sqlite3` CLI may be available — use Python's built-in `sqlite3` module.
- Keep scratch files outside the repository.
- Python on Windows wants `C:/...` paths, not git-bash `/c/...` paths.
