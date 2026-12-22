import 'package:flutter/material.dart';
import 'data/daily_icons.dart';
import 'data/repository.dart';
import 'settings_controller.dart';
import 'util/external_links.dart';
import 'screens/detail_screen.dart';
import 'screens/reading_screen.dart';

/// Dispatches the in-content `activity-run://` links used by the original app
/// to the corresponding Flutter screens.
///
/// Hosts:
///  * `GospelReadingActivityHost?name=...`     → scripture reading
///  * `DescriptionHolyActivityHost?id=...`      → saint's life (description_holiday)
///  * `DescriptionOtherActivityHost?...`        → multiplexed descriptions:
///      id_prayer / id_akafist  → prayers (by universal uid)
///      id_multi / id_one / id_sedmitsa → fasts
///      id_other                → description_other
class ActivityRouter {
  static final _repo = Repository.instance;

  static Future<void> open(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      debugPrint('ActivityRouter: unparseable link, ignored: $url');
      return;
    }

    if (uri.scheme != 'activity-run') {
      // A real external link (e.g. a source URL embedded in the content) — open
      // it in the browser, falling back to copying it if that is not possible.
      await openExternalUrl(context, url);
      return;
    }

    // `Uri.host` is normalised to lower case (RFC 3986 says the authority is
    // case-insensitive), while the database spells these hosts in camel case.
    // Comparing the raw spelling made every single link in the app dead.
    final host = uri.host.toLowerCase();
    final q = uri.queryParameters;

    if (host.startsWith('gospelreadingactivityhost')) {
      // The reading opens in the shared reader (same controls as a Bible page:
      // bookmark, source info, translation switch, day/night, font size). It
      // resolves the text itself, so it can re-resolve on a translation switch.
      final name = q['name'] ?? '';
      _push(context, ReadingScreen(reference: name));
      return;
    }

    if (host.startsWith('descriptionholyactivityhost')) {
      final id = int.tryParse(q['id'] ?? '');
      if (id == null) return;
      // The life opens in the interface language when it is translated, and
      // in the Russian original otherwise (per entry, never blank).
      final row = await _repo.holidayDescription(id,
          lang: Localizations.localeOf(context).languageCode);
      if (row == null || !context.mounted) return;
      // A calendar entry with a curated image — a Theotokos icon OR a saint —
      // opens the full description with the icon (and its source/licence) shown
      // at the top. Links with no curated icon open the description plain.
      final iconId = kTheotokosIconByActivityId[id] ?? kSaintIconByActivityId[id];
      final icon = iconId == null ? null : kDailyIcons[iconId];
      final lang =
          Localizations.localeOf(context).languageCode == 'en' ? 'en' : 'ru';
      _push(
        context,
        DetailScreen(
          title: row.name,
          subtitle: row.raw['name_title'] as String?,
          html: row.text ?? '',
          sourceLink: row.raw['link_source'] as String?,
          headerImageAsset: icon?.asset,
          headerCaption:
              icon == null ? null : '${icon.author(lang)} · ${icon.date(lang)}',
          headerSourceUrl: icon?.sourceUrl,
          headerLicense: icon?.license,
          lifeId: id,
          prayerLang: row.raw['lang'] as String?,
          prayerRaw: row.raw,
        ),
      );
      return;
    }

    if (host.startsWith('descriptionotheractivityhost')) {
      // Prayer links now carry a universal uid. Open in the reader's chosen
      // prayers language, falling back to Russian; the Church Slavonic font is
      // set only when the resolved text is actually cs.
      final prayersLang = SettingsController.instance.prayersLanguage;
      final prayerUid = q['id_prayer'] ?? q['id_akafist'];
      if (prayerUid != null) {
        final kind = q['id_prayer'] != null ? 'pr' : 'ak';
        final row = await _repo.prayerByUid(prayersLang, kind, prayerUid);
        if (row != null && context.mounted) {
          _push(context,
              DetailScreen(
                  title: row.name,
                  html: row.text ?? '',
                  churchSlavonic: row.raw['lang'] == 'cs',
                  prayerUid: prayerUid,
                  prayerKind: kind,
                  prayerLang: row.raw['lang'] as String?,
                  prayerRaw: row.raw));
        }
        return;
      }
      String? table;
      if (q['id_multi'] != null) table = 'multiday_post_years';
      if (q['id_one'] != null) table = 'oneday_post_years';
      if (q['id_sedmitsa'] != null) table = 'sedmitsa_post_years';
      if (q['id_other'] != null) table = 'description_other';
      if (table != null) {
        final id = int.tryParse(q['id_multi'] ??
                q['id_one'] ??
                q['id_sedmitsa'] ??
                q['id_other'] ??
                '') ??
            -1;
        final row = await _repo.postById(table, id);
        if (row != null && context.mounted) {
          _push(context,
              DetailScreen(title: row.name, html: row.text ?? ''));
        }
        return;
      }
    }

    debugPrint('ActivityRouter: no handler for $url');
  }

  static void _push(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }
}
