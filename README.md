# Orthodox Tradition (Православная Традиция)

An **offline** Orthodox companion in Russian and English: the full calendar of
feasts, fasts and saints of the Orthodox Church with the day's Scripture
readings, a prayer book, the Bible and the lives of the saints. A Flutter port
of the Android app «Православный календарь» (Orthodox Calendar), extended with
an English interface and English texts.

Everything is inside the app. It makes no network requests, has no accounts and
needs no permissions — it works the same with no signal as at a desk.

## Features

- **Calendar** — day and month views: the week and tone, the fast and meal rule,
  the saints and feasts of the day, an icon of the day, the Gospel and Epistle
  readings, troparia and kontakia, and the thought of St Theophan the Recluse.
  Pascha and the movable cycle are computed for any year.
- **Prayer book** — Russian (civil) and Church Slavonic; in English, either the
  public-domain texts of Nicolas Orloff, Isabel Hapgood and the World English
  Bible, or the Jordanville prayer book texts (morning and evening prayers,
  preparation for and thanksgiving after Holy Communion, akathists).
- **Bible** — the Russian Synodal translation; in English, Brenton's Septuagint
  with the King James New Testament, or the World English Bible — each arranged
  book for book and chapter for chapter with the Synodal.
- **Saints' lives, feasts, fasts, days of remembrance of the departed**, a
  dictionary of Orthodox terms and sayings of the Optina elders.
- **Two languages** — Russian and English interface; the prayer book and Bible
  languages are chosen separately.

## Platforms

Android, iOS, Windows, macOS and the web (<https://tradition.vandengrid.com>). On the
web the database runs in SQLite compiled to WebAssembly and is kept in the
browser's storage after the first visit.

```bash
flutter pub get
flutter run
flutter test
```

## Architecture

| Layer | Location | Notes |
|-------|----------|-------|
| Data | `lib/data/` | `sqflite` over the bundled SQLite database; `Repository` wraps every table. |
| Database | `assets/db/calendar.db.gz` | One gzip-compressed SQLite file (~19 MB, ~83 MB inflated), inflated into app storage on first launch and on every database version change (`AppDatabase`). |
| Calendar | `lib/calendar/` | Paschalia, the movable cycle (week, tone, fast season) and the lectionary computed from the date of Pascha. |
| Readings | `lib/data/gospel_reading.dart`, `readings_format.dart` | Resolves references such as `2 Тим.,IV:9-22` to verse text, and renders the day's readings in the interface language. |
| Content links | `lib/router.dart` | The in-content `activity-run://` links (saints, prayers, readings, fasts) used throughout the database HTML. |
| UI | `lib/screens/`, `lib/widgets/` | Material 3; HTML fragments rendered with `flutter_widget_from_html_core`. Localized with `gen_l10n` (ARB). |
| Tools | `tool/` | The Brenton/KJV Bible importer and the prayer identifier scheme. |

## Sources and credits

- The calendar, Russian and Church Slavonic prayers, Synodal Bible and saints'
  lives come from «Православный календарь» by Олександр Котюк
  (<https://github.com/AlexandrKozlovskiy/OrthodoxCalendar>, Apache License 2.0).
- English Bibles: Sir Lancelot C. L. Brenton, *The Septuagint Version of the Old
  Testament* (1844; Apocrypha 1851), the King James Version (1769 text) and the
  World English Bible — public domain, digital texts from eBible.org.
- English prayers: Nicolas Orloff's *Horologion* (1897), *Octoechos* (1898) and
  *General Menaion* (1899), and Isabel Hapgood's *Service Book* (1906) — public
  domain. The Jordanville prayer book texts come from St. Mary of Egypt
  Orthodox Church, Roswell, Georgia (<https://www.stmaryofegypt.org/library>).
- Icons of the day: public-domain photographs of Orthodox icons from Wikimedia
  Commons; each icon cites its source in the app.
- Church Slavonic is set in Ponomar Unicode (SIL Open Font License 1.1).

The reader's info panel shows the source of every translation and prayer, and
discloses any arrangement or edit. See [THIRD-PARTY-LICENSES.txt](THIRD-PARTY-LICENSES.txt).

## License

Vandengrid's own code is released under the [MIT License](LICENSE). The bundled
content keeps its own terms, listed in
[THIRD-PARTY-LICENSES.txt](THIRD-PARTY-LICENSES.txt): the calendar, prayers,
Bible and saints' lives derived from «Православный календарь» stay under the
Apache License 2.0 ([LICENSES/Apache-2.0.txt](LICENSES/Apache-2.0.txt)), the
Church Slavonic font under the SIL Open Font License, and the other texts are
public domain or cited to their source.

## Not ported

Android-only extras of the original: home-screen widgets, daily notifications
and scheduled receivers.
