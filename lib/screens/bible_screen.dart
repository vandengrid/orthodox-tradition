import 'package:flutter/material.dart';
import '../data/content_source.dart';
import '../data/repository.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../l10n/labels.dart';
import '../settings_controller.dart';
import '../theme.dart';
import '../user_data_controller.dart';
import '../util/external_links.dart';
import '../widgets/day_night_button.dart';
import '../widgets/html_view.dart';
import '../widgets/max_content_width.dart';
import '../widgets/reader_scroll_view.dart';
import '../widgets/reader_settings.dart';

/// Библия — the selected translation (Russian Synodal, Brenton/KJV, or the World
/// English Bible). Books → chapters → text. The translation comes from
/// [SettingsController.bibleTranslation]; each reader screen carries an info
/// button showing that translation's source, licence and any note.
class BibleScreen extends StatelessWidget {
  const BibleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repository.instance;
    return ListenableBuilder(
      listenable: SettingsController.instance,
      builder: (context, _) {
        final translation = SettingsController.instance.bibleTranslation;
        final l10n = AppLocalizations.of(context);
        return ContentScaffold(
          appBar: AppBar(
            title: Text(l10n.navBible),
            actions: [
              IconButton(
                tooltip: l10n.bibleRecent,
                icon: const Icon(Icons.history),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const BibleHistoryScreen())),
              ),
              IconButton(
                tooltip: l10n.tooltipOpenFavorites,
                icon: const Icon(Icons.bookmarks_outlined),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const BibleFavoritesScreen())),
              ),
              bibleInfoButton(context, translation),
            ],
          ),
          body: Column(
            children: [
              const _BibleContinueBar(),
              Expanded(
                child: FutureBuilder<List<NamedRow>>(
                  // Keyed by translation so switching it in Settings refetches.
                  key: ValueKey(translation),
                  future: repo.bibleBooks(translation: translation),
                  builder: (context, snap) {
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final books = snap.data!;
                    final base = Theme.of(context).textTheme.bodyLarge!;
                    return ListTileTheme(
                      data: ListTileThemeData(
                        titleTextStyle: base.copyWith(
                          fontSize: (base.fontSize ?? 16) * kContentFontScale,
                        ),
                      ),
                      child: ListView.separated(
                      itemCount: books.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final b = books[i];
                        return ListTile(
                          title: Text(b.name),
                          onTap: () =>
                              Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => _ChaptersScreen(
                              bookId: b.id,
                              bookName: b.name,
                              translation: translation,
                            ),
                          )),
                        );
                      },
                    ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Info button + dialog showing the source/licence (and note) of a Bible
/// translation — the same disclosure the prayer reader gives, via
/// [bibleSource]. Reused across the Bible reader screens.
Widget bibleInfoButton(BuildContext context, String translation) {
  final l10n = AppLocalizations.of(context);
  return IconButton(
    tooltip: l10n.prayerSourceLabel,
    icon: const Icon(Icons.info_outline),
    onPressed: () {
      final src = bibleSource(translation);
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.prayerSourceLabel),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(src.name),
                if (src.url.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  LinkText(src.url,
                      style: Theme.of(context).textTheme.bodySmall),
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
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.commonClose),
            ),
          ],
        ),
      );
    },
  );
}

/// The Continue button atop the Bible screen — reopens the last-read chapter at
/// its saved position. Rebuilds on [UserDataController]; renders nothing until
/// there is reading history (Recent and Favorites live in the app bar). A
/// bottom divider separates it from the books list when it is present.
class _BibleContinueBar extends StatelessWidget {
  const _BibleContinueBar();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: UserDataController.instance,
      builder: (context, _) {
        final cont = UserDataController.instance.bibleContinue;
        if (cont == null) return const SizedBox.shrink();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.play_arrow),
                  label: Text(
                    '${l10n.bibleContinue} · ${cont.bookName} ${cont.chapterName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: () => openBibleChapter(context, cont),
                ),
              ),
            ),
            const Divider(height: 1),
          ],
        );
      },
    );
  }
}

/// Opens a Bible chapter from a stored [BibleMark] (a favorite, a history entry
/// or Continue): loads the book's chapters in the mark's translation, finds the
/// chapter, and pushes the reader at the mark's saved scroll position.
Future<void> openBibleChapter(BuildContext context, BibleMark mark) async {
  final repo = Repository.instance;
  final chapters =
      await repo.bibleChapters(mark.bookId, translation: mark.translation);
  if (chapters.isEmpty || !context.mounted) return;
  var index = chapters
      .indexWhere((c) => (c.raw['chapter_id'] as int?) == mark.chapterId);
  if (index < 0) index = 0;
  final name =
      await repo.bibleBookName(mark.bookId, translation: mark.translation);
  if (!context.mounted) return;
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => _ReadScreen(
      bookId: mark.bookId,
      bookName: name ?? mark.bookName,
      chapters: chapters,
      index: index,
      translation: mark.translation,
      initialScroll: mark.scroll,
    ),
  ));
}

/// One row for a Bible favorite or history entry: book, chapter and translation,
/// tapping to open it, with a trailing action to remove just this entry.
Widget _bibleMarkTile(
  BuildContext context,
  BibleMark mark, {
  required IconData removeIcon,
  required String removeTooltip,
  required VoidCallback onRemove,
}) {
  final l10n = AppLocalizations.of(context);
  return ListTile(
    title: Text('${mark.bookName} — ${mark.chapterName}'),
    subtitle: Text(bibleTranslationLabel(l10n, mark.translation)),
    trailing: IconButton(
      tooltip: removeTooltip,
      icon: Icon(removeIcon),
      onPressed: onRemove,
    ),
    onTap: () => openBibleChapter(context, mark),
  );
}

/// The favorited Bible chapters. Each row opens the chapter and carries a filled
/// bookmark that removes it. Empty until the reader bookmarks a chapter.
class BibleFavoritesScreen extends StatelessWidget {
  const BibleFavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ContentScaffold(
      appBar: AppBar(title: Text(l10n.favoritesTitle)),
      body: ListenableBuilder(
        listenable: UserDataController.instance,
        builder: (context, _) {
          final favs = UserDataController.instance.bibleFavorites;
          if (favs.isEmpty) {
            return Center(child: Text(l10n.favoritesEmpty));
          }
          return ListView.separated(
            itemCount: favs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) => _bibleMarkTile(
              context,
              favs[i],
              removeIcon: Icons.bookmark,
              removeTooltip: l10n.tooltipRemoveFavorite,
              onRemove: () =>
                  UserDataController.instance.removeBibleFavorite(favs[i]),
            ),
          );
        },
      ),
    );
  }
}

/// The recent Bible chapters (the last [UserDataController.historyLimit]),
/// newest first. Each row reopens the chapter at its saved position and can be
/// removed; the app bar clears the whole history.
class BibleHistoryScreen extends StatelessWidget {
  const BibleHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ContentScaffold(
      appBar: AppBar(
        title: Text(l10n.bibleRecentTitle),
        actions: [
          ListenableBuilder(
            listenable: UserDataController.instance,
            builder: (context, _) =>
                UserDataController.instance.bibleHistory.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: l10n.tooltipClearHistory,
                        icon: const Icon(Icons.delete_sweep_outlined),
                        onPressed:
                            UserDataController.instance.clearBibleHistory,
                      ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: UserDataController.instance,
        builder: (context, _) {
          final hist = UserDataController.instance.bibleHistory;
          if (hist.isEmpty) {
            return Center(child: Text(l10n.favoritesEmpty));
          }
          return ListView.separated(
            itemCount: hist.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) => _bibleMarkTile(
              context,
              hist[i],
              removeIcon: Icons.close,
              removeTooltip: l10n.tooltipRemoveFavorite,
              onRemove: () => UserDataController.instance
                  .removeBibleHistoryEntry(hist[i]),
            ),
          );
        },
      ),
    );
  }
}

class _ChaptersScreen extends StatelessWidget {
  final int bookId;
  final String bookName;
  final String translation;
  const _ChaptersScreen({
    required this.bookId,
    required this.bookName,
    required this.translation,
  });

  @override
  Widget build(BuildContext context) {
    final repo = Repository.instance;
    return ContentScaffold(
      appBar: AppBar(
        title: Text(bookName),
        actions: [bibleInfoButton(context, translation)],
      ),
      body: FutureBuilder<List<NamedRow>>(
        future: repo.bibleChapters(bookId, translation: translation),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final chapters = snap.data!;
          return GridView.count(
            crossAxisCount: 5,
            padding: const EdgeInsets.all(8),
            children: [
              for (var i = 0; i < chapters.length; i++)
                Card(
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => _ReadScreen(
                        bookId: bookId,
                        bookName: bookName,
                        chapters: chapters,
                        index: i,
                        translation: translation,
                      ),
                    )),
                    child: Center(
                      child: Builder(builder: (context) {
                        final base = DefaultTextStyle.of(context).style;
                        return Text(
                          '${chapters[i].raw['chapter_id'] ?? chapters[i].name}',
                          style: base.copyWith(
                            fontSize: (base.fontSize ?? 14) * kContentFontScale,
                          ),
                        );
                      }),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Reads one chapter, with the whole book's chapters in hand so moving between
/// them is instant (they were already loaded with their text). Carries the same
/// reader controls as the prayer reader — the translation info button, a
/// **language** button that switches this book's translation for this viewing
/// only, and the A−/A+ font size — plus a chapter navigator (‹ ›) at the bottom.
class _ReadScreen extends StatefulWidget {
  final int bookId;
  final String bookName;
  final List<NamedRow> chapters;
  final int index;
  final String translation;

  /// Vertical pixel offset to restore on open (from Continue / history); 0 for a
  /// fresh open.
  final double initialScroll;

  const _ReadScreen({
    required this.bookId,
    required this.bookName,
    required this.chapters,
    required this.index,
    required this.translation,
    this.initialScroll = 0,
  });

  @override
  State<_ReadScreen> createState() => _ReadScreenState();
}

class _ReadScreenState extends State<_ReadScreen> {
  final _repo = Repository.instance;
  final _scroll = ScrollController();
  late int _index = widget.index;

  // The currently-shown translation and its chapters — replaced by the
  // transient language switch (which never touches the persisted default).
  late String _translation = widget.translation;
  late String _bookName = widget.bookName;
  late List<NamedRow> _chapters = widget.chapters;

  /// Translations this book exists in (for the switch). The two English-only
  /// books resolve in `web` alone, so the button stays hidden for them.
  List<String> _langs = const [];

  NamedRow get _chapter => _chapters[_index];

  int? get _chapterId => _chapter.raw['chapter_id'] as int?;

  @override
  void initState() {
    super.initState();
    _loadLanguages();
    // After the first frame — recording notifies [UserDataController], which
    // must not happen during this widget's own build, and the scroll restore
    // needs a laid-out viewport anyway.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _record(widget.initialScroll);
      if (widget.initialScroll > 0 && _scroll.hasClients) {
        _scroll.jumpTo(
            widget.initialScroll.clamp(0, _scroll.position.maxScrollExtent));
      }
    });
  }

  Future<void> _loadLanguages() async {
    final langs = await _repo.bibleTranslationsForBook(widget.bookId);
    if (mounted) setState(() => _langs = langs);
  }

  /// The current chapter as a stored mark.
  BibleMark _mark({double scroll = 0}) => BibleMark(
        translation: _translation,
        bookId: widget.bookId,
        chapterId: _chapterId ?? 0,
        bookName: _bookName,
        chapterName: _chapter.name,
        scroll: scroll,
      );

  /// Pushes the current chapter to the front of the reading history.
  void _record(double scroll) {
    if (_chapterId == null) return;
    UserDataController.instance.recordBibleOpen(_mark(scroll: scroll));
  }

  /// Saves the current scroll position onto this chapter's history entry.
  void _saveScroll() {
    if (!_scroll.hasClients || _chapterId == null) return;
    UserDataController.instance.updateBibleScroll(
        _translation, widget.bookId, _chapterId!, _scroll.offset);
  }

  Future<void> _switchTranslation(String t) async {
    if (t == _translation) return;
    final chapters = await _repo.bibleChapters(widget.bookId, translation: t);
    final name = await _repo.bibleBookName(widget.bookId, translation: t);
    if (chapters.isEmpty || !mounted) return;
    _saveScroll();
    setState(() {
      _translation = t;
      _chapters = chapters;
      _bookName = name ?? _bookName;
      // The book maps 1:1, so the chapter position holds; clamp defensively.
      if (_index > _chapters.length - 1) _index = _chapters.length - 1;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _record(0);
  }

  void _go(int i) {
    _saveScroll(); // remember where we left the chapter we are leaving
    setState(() => _index = i);
    // A new chapter starts at the top, not wherever the last one was scrolled to.
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _record(0);
  }

  @override
  void dispose() {
    _saveScroll();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ContentScaffold(
      maxWidth: double.infinity, // ReaderScrollView caps the text column itself
      appBar: AppBar(
        title: Text('$_bookName — ${_chapter.name}',
            maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          ListenableBuilder(
            listenable: UserDataController.instance,
            builder: (context, _) {
              final fav = _chapterId != null &&
                  UserDataController.instance
                      .isBibleFavorite(_translation, widget.bookId, _chapterId!);
              return IconButton(
                tooltip: fav
                    ? l10n.tooltipRemoveFavorite
                    : l10n.tooltipAddFavorite,
                icon: Icon(fav ? Icons.bookmark : Icons.bookmark_border),
                onPressed: _chapterId == null
                    ? null
                    : () => UserDataController.instance
                        .toggleBibleFavorite(_mark()),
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
      body: Column(
        children: [
          Expanded(
            child: ReaderScrollView(
              controller: _scroll,
              // Honours the reading-area preferences (font size + line spacing)
              // live, on top of the baked-in calibration.
              child: ListenableBuilder(
                listenable: SettingsController.instance,
                builder: (context, _) {
                  final settings = SettingsController.instance;
                  return HtmlView(_chapter.text ?? '',
                      textScale: kContentFontScale * settings.readerFontScale,
                      lineHeight: settings.readerLineHeight);
                },
              ),
            ),
          ),
          if (_chapters.length > 1)
            MaxContentWidth(child: _chapterNav(context, l10n)),
        ],
      ),
    );
  }

  Widget _chapterNav(BuildContext context, AppLocalizations l10n) {
    final hasPrev = _index > 0;
    final hasNext = _index < _chapters.length - 1;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            IconButton.filledTonal(
              tooltip: l10n.tooltipPreviousChapter,
              icon: const Icon(Icons.chevron_left),
              onPressed: hasPrev ? () => _go(_index - 1) : null,
            ),
            Expanded(
              child: Center(
                child: Text(
                  _chapter.name,
                  style: Theme.of(context).textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            IconButton.filledTonal(
              tooltip: l10n.tooltipNextChapter,
              icon: const Icon(Icons.chevron_right),
              onPressed: hasNext ? () => _go(_index + 1) : null,
            ),
          ],
        ),
      ),
    );
  }
}
