import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../theme.dart';
import '../util/app_version.dart';
import '../widgets/max_content_width.dart';
import '../widgets/orthodox_cross.dart';

/// Source of the original Android application this port is based on.
const _upstreamUrl = 'https://github.com/AlexandrKozlovskiy/OrthodoxCalendar';

/// The app's page on the Vandengrid site: every store badge and the web version.
const _storesUrl = 'https://vandengrid.com/portfolio/tradition';

/// The publisher line, shown on this page and on the licenses page.
const kAppLegalese = '© 2026 Vandengrid LLC';

class AboutScreen extends StatelessWidget {
  /// The version to show; defaults to [AppVersion.current], which the bootstrap
  /// reads from the installed package. Tests pass it directly so they never
  /// touch the plugin channel.
  final String? version;

  const AboutScreen({super.key, this.version});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final version = this.version ?? AppVersion.current;

    return ContentScaffold(
      appBar: AppBar(title: Text(l10n.navAbout)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        children: [
          // The app's own symbol, centred over the title: the one page where
          // there is room for it, and the drawer header already sets the pairing.
          const Center(child: OrthodoxCross(size: 56)),
          const SizedBox(height: 16),
          Center(
            child: Text(l10n.appName,
                textAlign: TextAlign.center, style: text.headlineSmall),
          ),
          const SizedBox(height: 2),
          Center(
            child: Text(l10n.appNameSecondary,
                style: text.titleMedium?.copyWith(
                  color: emphasisColor(context),
                  letterSpacing: 1.5,
                )),
          ),
          const SizedBox(height: 16),
          const Center(child: _OfflineBadge()),
          const SizedBox(height: 24),
          Text(l10n.aboutIntro, style: text.bodyMedium),
          const SizedBox(height: 24),
          _SectionTitle(l10n.aboutWhatsInside),
          _Feature(
              icon: Icons.calendar_month,
              name: l10n.navCalendar,
              summary: l10n.aboutFeatureCalendar),
          _Feature(
              icon: Icons.menu_book,
              name: l10n.navPrayers,
              summary: l10n.aboutFeaturePrayers),
          _Feature(
              icon: Icons.auto_stories,
              name: l10n.navBible,
              summary: l10n.aboutFeatureBible),
          _Feature(
              icon: Icons.search,
              name: l10n.navMenologion,
              summary: l10n.aboutFeatureMenologion),
          _Feature(
              icon: Icons.church_outlined,
              name: l10n.navHolidays,
              summary: l10n.aboutFeatureHolidays),
          _Feature(
              cross: true,
              name: l10n.navRemembrance,
              summary: l10n.aboutFeatureRemembrance),
          _Feature(
              icon: Icons.hourglass_empty,
              name: l10n.navFasts,
              summary: l10n.aboutFeatureFasts),
          _Feature(
              icon: Icons.help_outline,
              name: l10n.navReference,
              summary: l10n.aboutFeatureReference),
          const SizedBox(height: 8),
          Text(
            l10n.aboutAlso,
            style: text.bodySmall?.copyWith(color: emphasisColor(context)),
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 8),
          // A note on the language of historical texts (the saints' lives).
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1, right: 10),
                child: Icon(Icons.warning_amber_rounded,
                    size: 20, color: emphasisColor(context).withValues(alpha: 0.75)),
              ),
              Expanded(
                child: Text(
                  l10n.aboutHistoricalNote,
                  style: text.bodySmall?.copyWith(color: emphasisColor(context)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Divider(),
          // Left out rather than guessed when the platform cannot report it.
          if (version != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.aboutVersion),
              trailing: Text(version),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.aboutFlutterPort),
            subtitle: Text(l10n.aboutPortNote),
          ),
          _ExternalLink(
            title: l10n.aboutStoresTitle,
            note: l10n.aboutStoresNote,
            url: _storesUrl,
          ),
          _ExternalLink(title: l10n.aboutSourceTitle, url: _upstreamUrl),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.aboutLicenses),
            subtitle: Text(kAppLegalese,
                style: text.bodySmall?.copyWith(color: emphasisColor(context))),
            trailing: Icon(Icons.chevron_right, color: emphasisColor(context)),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'Orthodox Tradition',
              applicationVersion: version,
              applicationLegalese: kAppLegalese,
            ),
          ),
        ],
      ),
    );
  }
}

/// Says the quiet part of "offline-first" out loud.
///
/// An outlined pill rather than a filled one: the palette is monochrome, and a
/// filled chip here would read as a tappable action.
class _OfflineBadge extends StatelessWidget {
  const _OfflineBadge();

  @override
  Widget build(BuildContext context) {
    final color = emphasisColor(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: color.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off, size: 16, color: color),
            const SizedBox(width: 8),
            // Flexible, not a bare Text: at 412px the longer wording
            // («Работает полностью офлайн») overflowed the row by 33px, and a
            // larger system font scale can still push this one over.
            Flexible(
              child: Text(AppLocalizations.of(context).aboutOfflineBadge,
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(color: color)),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: emphasisColor(context),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                )),
      );
}

/// One menu entry, summarised in a single line.
///
/// The leading glyphs deliberately repeat the drawer's, so the page reads as a
/// map of the menu rather than a second, differently-illustrated list.
class _Feature extends StatelessWidget {
  final IconData? icon;

  /// Draws the eight-pointed cross instead of a font icon — the drawer uses it
  /// for Дни поминовения, and there is no Material glyph for it.
  final bool cross;
  final String name;
  final String summary;

  const _Feature({
    this.icon,
    this.cross = false,
    required this.name,
    required this.summary,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = emphasisColor(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 30,
            child: Align(
              alignment: Alignment.topLeft,
              child: cross
                  ? const OrthodoxCross(size: 20)
                  : Icon(icon, size: 20, color: muted),
            ),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: text.bodyMedium,
                children: [
                  TextSpan(
                      text: name,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  TextSpan(text: ' — $summary', style: TextStyle(color: muted)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A link out of the app: the app's page with every store and the web version,
/// or the original project's source.
///
/// An outward-facing action, so it is explicit about leaving:
/// the URL is shown in full and the trailing glyph says "opens elsewhere". If no
/// browser answers — plausible on a device kept offline — the address is copied
/// to the clipboard instead of failing silently.
class _ExternalLink extends StatelessWidget {
  final String title;

  /// An optional line above the URL saying what is there.
  final String? note;
  final String url;

  const _ExternalLink({required this.title, this.note, required this.url});

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final copiedMessage = AppLocalizations.of(context).linkCopied;
    var opened = false;
    try {
      opened = await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (opened) return;
    await Clipboard.setData(ClipboardData(text: url));
    messenger.showSnackBar(
      SnackBar(content: Text(copiedMessage)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: emphasisColor(context));
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(note == null ? url : '$note\n$url', style: small),
      trailing: Icon(Icons.open_in_new, size: 18, color: emphasisColor(context)),
      onTap: () => _open(context),
    );
  }
}
