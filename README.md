<p align="center">
  <img src="docs/app-icon.png" width="112" height="112" alt="Orthodox Tradition app icon">
</p>

<h1 align="center">Orthodox Tradition</h1>

<p align="center">
  <b>Православная Традиция</b><br>
  The Orthodox calendar, the day's readings, a prayer book and the Bible —<br>
  in English and Russian, fully offline. Free, no ads, no account.
</p>

<p align="center">
  <a href="https://apps.apple.com/app/id6843519869"><img src="docs/badges/app-store.svg" height="40" alt="Download on the App Store"></a>
  &nbsp;
  <a href="https://play.google.com/store/apps/details?id=com.vandengrid.orthodox_way"><img src="docs/badges/google-play.png" height="40" alt="Get it on Google Play"></a>
</p>

<p align="center">
  <a href="https://apps.apple.com/app/id6843519869?platform=mac"><img src="docs/badges/mac-app-store.svg" height="40" alt="Download on the Mac App Store"></a>
  &nbsp;
  <a href="https://apps.microsoft.com/detail/9PNCNSFT9L2V?mode=direct"><img src="docs/badges/microsoft-store.svg" height="40" alt="Get it from Microsoft"></a>
  &nbsp;
  <a href="https://tradition.vandengrid.com"><img src="docs/badges/web.svg" height="40" alt="Open in your browser"></a>
</p>

<p align="center">
  <sub>iPhone &amp; iPad · Android · Mac · Windows · any modern browser</sub>
</p>

<p align="center">
  <img src="store-screenshots/android/en/1-day.png" width="180" alt="The day: saints, feasts, the fast and the readings">
  <img src="store-screenshots/android/en/2-icon.png" width="180" alt="The icon of the day">
  <img src="store-screenshots/android/en/3-month.png" width="180" alt="The month view">
  <img src="store-screenshots/android/en/4-prayers.png" width="180" alt="Morning prayers">
</p>

## About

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

## Building from source

One Flutter codebase for Android, iOS, macOS, Windows and the web. On the web the
database runs in SQLite compiled to WebAssembly and is kept in the browser's
storage after the first visit.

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
- Church Slavonic is set in Ponomar Unicode, and everything else in Roboto
  (both SIL Open Font License 1.1).

The reader's info panel shows the source of every translation and prayer, and
discloses any arrangement or edit. See [THIRD-PARTY-LICENSES.txt](THIRD-PARTY-LICENSES.txt).

## License

Vandengrid's own code is released under the [MIT License](LICENSE). The bundled
content keeps its own terms, listed in
[THIRD-PARTY-LICENSES.txt](THIRD-PARTY-LICENSES.txt): the calendar, prayers,
Bible and saints' lives derived from «Православный календарь» stay under the
Apache License 2.0 ([LICENSES/Apache-2.0.txt](LICENSES/Apache-2.0.txt)), the
fonts (Ponomar Unicode and Roboto) under the SIL Open Font License, and the other texts are
public domain or cited to their source.

## Not ported

Android-only extras of the original: home-screen widgets, daily notifications
and scheduled receivers.
