import 'package:flutter/material.dart';

import '../data/daily_icons.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import '../util/external_links.dart';

/// A small, muted, tappable citation line — "Wikimedia Commons · Public domain" —
/// opening the icon's source page. Shared by the home icon dialog and the
/// in-content detail header, so every displayed icon cites its source + licence.
Widget iconSourceLine(BuildContext context,
    {required String url, required String license}) {
  final l10n = AppLocalizations.of(context);
  final licenceLabel =
      license == 'PD' ? l10n.licensePublicDomain : license;
  final style = Theme.of(context).textTheme.labelSmall?.copyWith(
        color: emphasisColor(context),
      );
  return InkWell(
    onTap: () => openExternalUrl(context, url),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.open_in_new, size: 12, color: emphasisColor(context)),
          const SizedBox(width: 4),
          Flexible(
            child: Text('Wikimedia Commons · $licenceLabel',
                style: style, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    ),
  );
}

/// Shows an icon large, with its name and provenance (author · era) in the
/// interface language, and a source/licence citation. Used by the home "Icon of
/// the day" card. When [onReadMore] is given (the icon maps to a saint/icon that
/// has a description), a "Read more" button opens that detail page.
Future<void> showIconDialog(BuildContext context, DailyIcon icon, String lang,
    {VoidCallback? onReadMore}) {
  final theme = Theme.of(context);
  final l10n = AppLocalizations.of(context);
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Image.asset(icon.asset, fit: BoxFit.contain),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(icon.name(lang), style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text('${icon.author(lang)} · ${icon.date(lang)}',
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: emphasisColor(context))),
                    const SizedBox(height: 6),
                    iconSourceLine(context,
                        url: icon.sourceUrl, license: icon.license),
                    if (onReadMore != null) ...[
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () {
                          Navigator.of(context).pop();
                          onReadMore();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.menu_book_outlined,
                                  size: 16, color: emphasisColor(context)),
                              const SizedBox(width: 6),
                              Text(l10n.iconReadMore,
                                  style: theme.textTheme.bodyMedium
                                      ?.copyWith(color: emphasisColor(context))),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
