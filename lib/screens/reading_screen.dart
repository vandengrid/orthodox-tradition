import 'package:flutter/material.dart';

import '../data/gospel_reading.dart';
import '../data/readings_format.dart';
import '../data/repository.dart';
import '../l10n/app_localizations.dart';
import '../l10n/labels.dart';
import '../settings_controller.dart';
import '../theme.dart';
import '../user_data_controller.dart';
import '../widgets/day_night_button.dart';
import '../widgets/html_view.dart';
import '../widgets/max_content_width.dart';
import '../widgets/reader_scroll_view.dart';
import '../widgets/reader_settings.dart';
import 'bible_screen.dart' show bibleInfoButton;

/// A scripture reading opened from the calendar (an Apostle/Gospel citation).
///
/// It reads like a Bible page and carries the same controls: a **bookmark** that
/// saves the reading's starting chapter as an ordinary Bible favorite, an
/// **info** button (the translation's source/licence), a **translation switch**
/// (when the book exists in more than one), plus the day/night toggle and the
/// reading-settings gear. The book name is the app-bar title and the citation is
/// the subtitle.
///
/// Unlike the Bible reader, it **does not record the reading into the Bible
/// history** — a liturgical reading is not chapter browsing. The back button is
/// the ordinary pop, so it returns to the calendar it was opened from.
class ReadingScreen extends StatefulWidget {
  /// The citation as stored in the DB, e.g. `1 Кор.,I:26-29`.
  final String reference;
  const ReadingScreen({super.key, required this.reference});

  @override
  State<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends State<ReadingScreen> {
  final _repo = Repository.instance;

  // The reading opens in the user's Bible translation, and the switch overrides
  // it for this view only (never writes back — like the Bible reader's switch).
  late String _translation = SettingsController.instance.bibleTranslation;

  GospelReadingResult? _result;
  String _chapterName = '';
  List<String> _langs = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result =
        await GospelReading(_repo).resolve(widget.reference, translation: _translation);
    // The starting chapter's display name, for the bookmark's list label.
    var chapterName = '';
    if (result.bookId > 0 && result.chapterId > 0) {
      final chapters =
          await _repo.bibleChapters(result.bookId, translation: _translation);
      for (final c in chapters) {
        if (c.raw['chapter_id'] == result.chapterId) {
          chapterName = c.name;
          break;
        }
      }
    }
    final langs = result.bookId > 0
        ? await _repo.bibleTranslationsForBook(result.bookId)
        : const <String>[];
    if (!mounted) return;
    setState(() {
      _result = result;
      _chapterName = chapterName;
      _langs = langs;
      _loading = false;
    });
  }

  Future<void> _switchTranslation(String t) async {
    if (t == _translation) return;
    setState(() {
      _translation = t;
      _loading = true;
    });
    await _load();
  }

  /// The citation under the title, in the interface language: Russian keeps the
  /// stored form `( Лк.,I:39-49,56 )` exactly; English reads
  /// `(Luke 1:39-49, 56)`, falling back to the stored form if it cannot parse.
  String _subtitle(BuildContext context, String reference) {
    final lang = Localizations.localeOf(context).languageCode;
    if (lang != 'en') return '( $reference )';
    final local = ReadingsFormat.citation(reference, lang: lang);
    return local == null ? '( $reference )' : '($local)';
  }

  /// The reading's starting chapter as a bookmarkable Bible mark, or null when
  /// the reference did not resolve to a chapter.
  BibleMark? _chapterMark() {
    final r = _result;
    if (r == null || r.bookId <= 0 || r.chapterId <= 0) return null;
    return BibleMark(
      translation: _translation,
      bookId: r.bookId,
      chapterId: r.chapterId,
      bookName: r.title,
      chapterName: _chapterName,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final r = _result;
    final title = (r == null || r.title.isEmpty)
        ? (r != null && r.reference.isNotEmpty ? r.reference : l10n.gospelTitle)
        : r.title;
    final mark = _chapterMark();
    return ContentScaffold(
      maxWidth: double.infinity, // ReaderScrollView caps the text column itself
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (mark != null)
            ListenableBuilder(
              listenable: UserDataController.instance,
              builder: (context, _) {
                final fav = UserDataController.instance.isBibleFavorite(
                    mark.translation, mark.bookId, mark.chapterId);
                return IconButton(
                  tooltip: fav
                      ? l10n.tooltipRemoveFavorite
                      : l10n.tooltipAddFavorite,
                  icon: Icon(fav ? Icons.bookmark : Icons.bookmark_border),
                  onPressed: () =>
                      UserDataController.instance.toggleBibleFavorite(mark),
                );
              },
            ),
          bibleInfoButton(context, _translation),
          if (_langs.length > 1)
            PopupMenuButton<String>(
              tooltip: l10n.tooltipPrayerLanguage,
              initialValue: _translation,
              icon: const Icon(Icons.translate),
              onSelected: _switchTranslation,
              itemBuilder: (_) => [
                for (final code in _langs)
                  PopupMenuItem(
                      value: code,
                      child: Text(bibleTranslationLabel(l10n, code))),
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
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ReaderScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (r != null && r.reference.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(_subtitle(context, r.reference),
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    color: emphasisColor(context),
                                  )),
                    ),
                  ListenableBuilder(
                    listenable: SettingsController.instance,
                    builder: (context, _) {
                      final settings = SettingsController.instance;
                      return HtmlView(
                        r?.body ?? '',
                        textScale: kContentFontScale * settings.readerFontScale,
                        lineHeight: settings.readerLineHeight,
                      );
                    },
                  ),
                ],
              ),
            ),
    );
  }
}
