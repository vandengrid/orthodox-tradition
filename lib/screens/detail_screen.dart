import 'package:flutter/material.dart';
import '../data/content_source.dart';
import '../data/repository.dart';
import '../l10n/app_localizations.dart';
import '../l10n/labels.dart';
import '../settings_controller.dart';
import '../theme.dart';
import '../user_data_controller.dart';
import '../util/external_links.dart';
import '../widgets/day_night_button.dart';
import '../widgets/html_view.dart';
import '../widgets/icon_view.dart';
import '../widgets/max_content_width.dart';
import '../widgets/reader_scroll_view.dart';
import '../widgets/reader_settings.dart';

/// Generic reader screen: a title (and optional subtitle / source) above an
/// HTML body. Used for saints' lives, prayers, fasts, descriptions, etc.
///
/// When opened on a prayer (a [prayerUid]/[prayerKind] is given) or on a
/// saint's life / icon history (a [lifeId]), the app bar gains two extra
/// controls: an **info** button showing the text's source and licence, and a
/// **language** button that switches the language of *this* text for *this*
/// viewing only — a transient choice that resets when the reader is left (it
/// never touches the persisted default or the list).
class DetailScreen extends StatefulWidget {
  final String title;
  final String? subtitle;
  final String html;
  final String? sourceLink;
  final bool churchSlavonic;

  /// Optional image shown at the top of the body — the icon for a Theotokos-icon
  /// entry, with [headerCaption] (author · era) and a source/licence citation
  /// ([headerSourceUrl] + [headerLicense]) beneath it.
  final String? headerImageAsset;
  final String? headerCaption;
  final String? headerSourceUrl;
  final String? headerLicense;

  /// Prayer context (optional). Present → the info + language buttons appear.
  final String? prayerUid;
  final String? prayerKind; // 'pr' | 'ak'
  final String? prayerLang; // language it opened in
  final Map<String, Object?> prayerRaw; // provenance of the opened prayer

  /// Life context (optional): the `description_holiday` id. Its language and
  /// provenance ride in [prayerLang] / [prayerRaw], the same keys a prayer uses.
  final int? lifeId;

  const DetailScreen({
    super.key,
    required this.title,
    required this.html,
    this.subtitle,
    this.sourceLink,
    this.churchSlavonic = false,
    this.headerImageAsset,
    this.headerCaption,
    this.headerSourceUrl,
    this.headerLicense,
    this.prayerUid,
    this.prayerKind,
    this.prayerLang,
    this.prayerRaw = const {},
    this.lifeId,
  });

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  final _repo = Repository.instance;

  // The currently-shown text. Starts from the widget and, in prayer mode, is
  // replaced by the transient language switch.
  late String _title = widget.title;
  late String? _subtitle = widget.subtitle;
  late String _html = widget.html;
  late bool _cs = widget.churchSlavonic;
  late Map<String, Object?> _raw = widget.prayerRaw;
  late String? _lang = widget.prayerLang;

  /// Languages this prayer actually exists in (for the switch). Empty until
  /// loaded, and while it has 0 or 1 entries the language button stays hidden.
  List<String> _langs = const [];

  bool get _isPrayer => widget.prayerUid != null && widget.prayerKind != null;
  bool get _isLife => widget.lifeId != null;

  @override
  void initState() {
    super.initState();
    if (_isPrayer || _isLife) _loadLanguages();
  }

  Future<void> _loadLanguages() async {
    final langs = _isLife
        ? await _repo.holidayDescriptionLanguages(widget.lifeId!)
        : await _repo.prayerLanguages(widget.prayerKind!, widget.prayerUid!);
    if (mounted) setState(() => _langs = langs);
  }

  Future<void> _switchLanguage(String lang) async {
    if (lang == _lang) return;
    final row = _isLife
        ? await _repo.holidayDescription(widget.lifeId!, lang: lang)
        : await _repo.prayerByUid(lang, widget.prayerKind!, widget.prayerUid!);
    if (row == null || !mounted) return;
    setState(() {
      _lang = (row.raw['lang'] as String?) ?? lang;
      _title = row.name;
      if (_isLife) _subtitle = row.raw['name_title'] as String?;
      _html = row.text ?? '';
      _cs = _lang == 'cs';
      _raw = row.raw;
    });
  }

  void _showInfo(AppLocalizations l10n) {
    final src = _isLife ? descriptionSource(_raw) : prayerSource(_raw);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.prayerSourceLabel),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(src.name),
            if (src.url.isNotEmpty) ...[
              const SizedBox(height: 8),
              LinkText(src.url, style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: 12),
            Text('${l10n.prayerLicenseLabel}: ${src.license}',
                style: Theme.of(context).textTheme.bodyMedium),
            if (src.licenseUrl.isNotEmpty)
              LinkText(src.licenseUrl,
                  style: Theme.of(context).textTheme.bodySmall),
            if (src.note.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(l10n.prayerEditNoteLabel,
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(src.note, style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonClose),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ContentScaffold(
      appBar: AppBar(
        // A Church Slavonic title needs the Slavonic face too, or the app-bar
        // font renders its titla and accents in a plain sans. Merged, not
        // replaced, so the app-bar colour and size survive.
        title: Text(_title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _cs ? const TextStyle(fontFamily: 'Ponomar') : null),
        actions: [
          if (_isPrayer)
            ListenableBuilder(
              listenable: UserDataController.instance,
              builder: (context, _) {
                final fav = UserDataController.instance
                    .isPrayerFavorite(widget.prayerKind!, widget.prayerUid!);
                return IconButton(
                  tooltip: fav
                      ? l10n.tooltipRemoveFavorite
                      : l10n.tooltipAddFavorite,
                  icon: Icon(fav ? Icons.bookmark : Icons.bookmark_border),
                  onPressed: () => UserDataController.instance
                      .togglePrayerFavorite(
                          widget.prayerKind!, widget.prayerUid!, _title,
                          lang: _lang ?? 'ru'),
                );
              },
            ),
          if (_isPrayer || _isLife)
            IconButton(
              tooltip: l10n.tooltipPrayerInfo,
              icon: const Icon(Icons.info_outline),
              onPressed: () => _showInfo(l10n),
            ),
          // Only offer the switch when the text exists in more than one language.
          if ((_isPrayer || _isLife) && _langs.length > 1)
            PopupMenuButton<String>(
              tooltip: l10n.tooltipPrayerLanguage,
              initialValue: _lang,
              icon: const Icon(Icons.translate),
              onSelected: _switchLanguage,
              itemBuilder: (_) => [
                for (final code in _langs)
                  PopupMenuItem(
                      value: code,
                      child: Text(_isLife
                          ? contentLanguageLabel(l10n, code)
                          : prayersLanguageLabel(l10n, code))),
              ],
            ),
          const DayNightButton(),
          IconButton(
            tooltip: l10n.readerSettingsTitle,
            icon: const Icon(Icons.tune),
            onPressed: () => showReaderSettingsSheet(context),
          ),
        ],
      ),
      maxWidth: double.infinity, // ReaderScrollView caps the text column itself
      body: ReaderScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // A text we translated (ai_translation 'y') says so first.
            if (_isLife && _raw['ai_translation'] == 'y')
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AiTranslationBadge(lang: _lang ?? 'ru'),
              ),
            if (widget.headerImageAsset != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 260),
                      child: Image.asset(widget.headerImageAsset!,
                          fit: BoxFit.contain),
                    ),
                    if (widget.headerCaption != null &&
                        widget.headerCaption!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(widget.headerCaption!,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: emphasisColor(context),
                                )),
                      ),
                    if (widget.headerSourceUrl != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: iconSourceLine(context,
                            url: widget.headerSourceUrl!,
                            license: widget.headerLicense ?? 'PD'),
                      ),
                  ],
                ),
              ),
            if (_subtitle != null && _subtitle!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _subtitle!,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: emphasisColor(context),
                      ),
                ),
              ),
            // The reader honours the reading-area preferences (font size + line
            // spacing) live, so the in-reader settings sheet redraws this text as
            // its sliders move; ListenableBuilder also reflects a change made in
            // the Settings screen on return without reopening the reader.
            ListenableBuilder(
              listenable: SettingsController.instance,
              builder: (context, _) {
                final settings = SettingsController.instance;
                return HtmlView(
                  _html,
                  churchSlavonic: _cs,
                  textScale: kContentFontScale * settings.readerFontScale,
                  lineHeight: settings.readerLineHeight,
                );
              },
            ),
            // A prayer's source lives behind the info button, and so does a
            // translated life's; the Russian original of a life (and other
            // content) still shows its source line here as well.
            if (!_isPrayer &&
                (_lang == null || _lang == 'ru') &&
                widget.sourceLink != null &&
                widget.sourceLink!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: LinkText(
                  widget.sourceLink!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}


/// A soft notice above an AI-translated text: a small badge that opens the
/// explanation. Worded in the language of the text ([aiTranslationNotice]).
class AiTranslationBadge extends StatelessWidget {
  const AiTranslationBadge({super.key, required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context) {
    final notice = aiTranslationNotice(lang);
    final scheme = Theme.of(context).colorScheme;
    final color = emphasisColor(context);
    return Semantics(
      button: true,
      label: notice.badge,
      child: Material(
        color: scheme.secondaryContainer.withValues(alpha: 0.45),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => _showDetails(context, notice),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome, size: 14, color: color),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(notice.badge,
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium
                          ?.copyWith(color: color)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDetails(BuildContext context, ({String badge, String details}) notice) {
    final l10n = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.auto_awesome, color: emphasisColor(context)),
            const SizedBox(width: 10),
            Flexible(child: Text(notice.badge)),
          ],
        ),
        content: Text(notice.details),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonClose),
          ),
        ],
      ),
    );
  }
}
