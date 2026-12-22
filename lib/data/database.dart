import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'database_platform.dart';

/// Opens the bundled calendar database.
///
/// The database is shipped as a gzip-compressed asset (`calendar.db.gz`,
/// ~15 MB) and inflated into the app's documents directory on first launch —
/// this mirrors the original Android app, which unpacks a set of zipped SQL
/// scripts into a 72 MB SQLite file on the device.
///
/// Updating the bundled data (e.g. adding a new year's calendar) only reaches
/// existing installs if the inflated copy is rebuilt. The original app does
/// this via `SQLiteOpenHelper.DATABASE_VERSION` (it bumps the constant, and
/// `onUpgrade` drops `data_calendar` & friends and re-runs the SQL scripts).
/// We ship a prebuilt single file, so the equivalent is simpler: bump
/// [_dbVersion] whenever `calendar.db.gz` changes and re-inflate when the
/// version recorded on disk no longer matches.
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const _assetGz = 'assets/db/calendar.db.gz';

  /// Bump this whenever the bundled `calendar.db.gz` is regenerated so existing
  /// installs re-inflate the new data. Started from the upstream app's
  /// `DATABASE_VERSION` (104 = the 2026 calendar release); our changes since:
  /// v143: the info notes of entry 560 name only its source.
  /// v142: nine entries from OrthodoxWiki, Wikipedia, pck.kz and sobor.by (3,733 English);
  ///   ai_translation in description_holiday_l10n and content_sources.
  /// v141: entries 1057 and 2210 carry the Pravoslavie.Ru church calendar texts.
  /// v140: English for the movable feasts, synaxes and the rest (3,729 in all),
  ///   95 more corrections; entry 560 takes the Pravoslavie.Ru life (content_sources).
  /// v139: English lives for August (3,613 in all) and 168 more corrections.
  /// v138: English lives for July (3,318 in all) and 110 more corrections.
  /// v137: English lives for June (3,060 in all) and 115 more corrections.
  /// v136: English lives for May (2,809 in all) and 111 more corrections.
  /// v135: English lives for April (2,592 in all) and 111 more corrections.
  /// v134: English lives for March (2,389 in all) and 97 more corrections.
  /// v133: English lives for February (2,119 in all) and 78 more corrections.
  /// v132: English lives for January (1,842 in all) and 150 more corrections.
  /// v131: English lives for October–December (1,575 entries in all) and the
  /// validated corrections of the Russian source with their notes
  /// (content_corrections).
  /// v130: translated saints' lives and icon histories — a new
  /// `description_holiday_l10n` table, one row per `(_id, lang)`, built by
  /// tool/content_l10n from content/l10n; the Russian `description_holiday` is
  /// unchanged and stays the per-entry fallback. First set: English, September.
  /// v129: a second English Bible — `bible_bk` / `bible_book_bk` hold Brenton's
  /// Septuagint Old Testament with the King James New Testament (and its
  /// 2 Esdras), both public domain via ebible.org, on the Synodal book ids;
  /// built by `tool/import_bible_brenton_kjv.py`. Selected by `brenton_kjv`,
  /// now the English default. And a second English prayer set, `EN - Jordanville`
  /// (`prayers_jv_pr` / `prayers_jv_ak` + `prayer_sections` rows for `jv`): the
  /// morning and evening prayers, the preparation for and thanksgiving after Holy
  /// Communion, the parish's three canons and two akathists, from St. Mary of
  /// Egypt Orthodox Church (ROCOR), Roswell, Georgia, used with permission; each
  /// on its Russian etalon uid.
  /// v128: the English WEB (`bible_en`/`bible_book_en`) reordered to the Russian
  /// Synodal book order, so each WEB book shares its Synodal counterpart's `_id`
  /// (a 1:1 map for the reader's translation switch). The Slavonic order (Catholic
  /// Epistles before St Paul), the Letter of Jeremiah split out of Baruch as its
  /// own book, the Prayer of Manasseh and 4 Maccabees moved after Revelation. The
  /// inline per-psalm renumbering notes were removed from the chapter bodies —
  /// the disclosure now lives only in the reader's info panel (`bibleSource`).
  /// v127: the English WEB Psalter renumbered to the Septuagint/Orthodox
  /// numbering (so e.g. the Miserere is Psalm 50, not the Masoretic 51), with an
  /// inline note per renumbered psalm; and the English prayer book's Selected
  /// Psalms (26, 50, 90) plus the morning rule's Psalm 50 now use the WEB text
  /// (the Hapgood/Coverdale Psalm 50 replaced). English prayers option renamed
  /// "Orloff/Hapgood/WEB".
  /// v126: English Bible added — `bible_en` / `bible_book_en` hold the World
  /// English Bible with Deuterocanon (ebible.org, public domain) in its own
  /// native structure (Greek Esther & Daniel, Psalm 151, Masoretic numbering);
  /// selected by the `web` Bible-translation option.
  /// v125: English `en_*_holiday` translations extended to all of August
  /// (civil month 8) — the fixed daily commemorations are now fully English
  /// for the whole year (Sep–Aug).
  /// v124: English `en_*_holiday` translations extended to all of July
  /// (civil month 7).
  /// v123: English `en_*_holiday` translations extended to all of June
  /// (civil month 6).
  /// v122: English `en_*_holiday` translations extended to all of May
  /// (civil month 5).
  /// v121: English `en_*_holiday` translations extended to all of April
  /// (civil month 4).
  /// v120: English `en_*_holiday` translations extended to all of March
  /// (civil month 3).
  /// v119: English `en_*_holiday` translations extended to all of February
  /// (civil month 2).
  /// v118: English `en_*_holiday` translations extended to all of January
  /// (civil month 1).
  /// v117: English `en_*_holiday` translations extended to all of December
  /// (civil month 12).
  /// v116: English `en_*_holiday` translations extended to all of November
  /// (civil month 11).
  /// v115: English `en_*_holiday` translations extended to all of October
  /// (civil month 10).
  /// v114: English `en_*_holiday` translations extended to all of September
  /// (civil month 9) — the ROCOR/OCA daily commemorations for the month.
  /// v113: English translations of the fixed (year-independent) daily
  /// commemoration lists added to `data_calendar` as sibling columns
  /// `en_great_holiday`/`en_big_holiday`/`en_holiday`/`en_icon_holiday`
  /// (ROCOR/OCA renderings; markup and saint-life link ids preserved). Shown
  /// when the interface is English, per-cell Russian fallback otherwise.
  /// v112: two prayers the Russian rule includes but Orloff omitted from his
  /// morning selection — the Symbol of Faith and St Basil the Great's sixth
  /// prayer — added into the English morning rule (`prayers_en_pr` sort 1) from
  /// Orloff's own translation of the Midnight Office; the row's editorial note
  /// discloses it.
  /// v111: English common troparia & kontakia added to `prayers_en_pr` (a new
  /// "Common Troparia and Kontakia" section): the resurrectional troparia &
  /// kontakia of the 8 tones (Orloff *Octoechos*, 1898) and 24 saint-category
  /// commons (Orloff *General Menaion*, 1899). All verbatim (no imperial content).
  /// v110: English daily-office ordinaries added to `prayers_en_pr` (Matins,
  /// Vespers, Great Compline, the Daily Midnight Office — Orloff *Horologion*,
  /// 1897). Edited prayers (those whose 1897 imperial commemorations were made
  /// modern-neutral) now carry an editorial note in a new `src_note` column,
  /// shown in the reader's info panel.
  /// v109: English liturgical services added to `prayers_en_pr` (Six Psalms, the
  /// First/Third/Sixth/Ninth Hours, Typika — Orloff *Horologion*, 1897), in a new
  /// "Liturgical Services" section.
  /// v108: English morning & evening prayer rules added to `prayers_en_pr`
  /// (public-domain Orloff *Horologion*, 1897), in the "Prayer Rules" section.
  /// v107: prayers re-keyed by a universal UUID (`uid`) generated on the Russian
  /// etalon and reused across languages, plus a universal `section_uid` with
  /// localized names in `prayer_sections`; the integer `_id`/`id2`/group tables
  /// are gone and the in-content prayer links now carry the uid.
  /// v106: added `prayers_en_pr` / `prayers_en_ak` — a partial English prayer
  /// set (public-domain Hapgood text).
  /// v105: Church Slavonic prayer text converted from the legacy Canonic (UCS)
  /// font encoding to Unicode, so it renders in the bundled Ponomar face.
  static const _dbVersion = 143;

  Database? _db;
  Database get db => _db!;

  Future<Database> open() async {
    if (_db != null) return _db!;
    // A file in the app's support directory, or the browser's storage on the
    // web (see database_platform.dart).
    _db = await openBundledDatabase(assetGz: _assetGz, version: _dbVersion);
    return _db!;
  }

  /// Opens an existing database file directly, skipping asset inflation and the
  /// platform application-support directory.
  ///
  /// Lets tests exercise repository queries and screen rendering against real
  /// data without a plugin-backed path lookup. [readOnly] defaults to what
  /// [open] uses, so a test cannot pass on a handle production would not have.
  @visibleForTesting
  Future<Database> openFile(String path, {bool readOnly = false}) async {
    _db = await openDatabaseFile(path, readOnly: readOnly);
    return _db!;
  }
}
