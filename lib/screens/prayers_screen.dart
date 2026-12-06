import 'package:flutter/material.dart';
import '../data/repository.dart';
import '../l10n/app_localizations.dart';
import '../l10n/labels.dart';
import '../settings_controller.dart';
import '../theme.dart';
import '../user_data_controller.dart';
import '../data/models.dart';
import 'detail_screen.dart';
import '../widgets/max_content_width.dart';
import '../widgets/app_bar_tabs.dart';

/// Молитвослов — prayers in Russian (civil) or Church Slavonic, organised into
/// "Молитвенные правила" (pr) and "Акафисты" (ak) groups. Includes troparia of
/// the day by weekday.
class PrayersScreen extends StatefulWidget {
  const PrayersScreen({super.key});

  @override
  State<PrayersScreen> createState() => _PrayersScreenState();
}

class _PrayersScreenState extends State<PrayersScreen> {
  final _repo = Repository.instance;

  /// Seeded from the persisted default in Settings, then a transient per-visit
  /// choice: the app-bar language button changes it here only and never writes
  /// it back, so the default stays whatever the user set in Settings.
  String _lang = SettingsController.instance.prayersLanguage; // ru | cs

  final _query = TextEditingController();
  bool _searching = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) _query.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = _lang == 'cs';
    return DefaultTabController(
      length: 3,
      child: ContentScaffold(
        appBar: AppBar(
          title: _searching
              ? TextField(
                  controller: _query,
                  autofocus: true,
                  style: const TextStyle(color: kAppBarForeground),
                  cursorColor: kAppBarForeground,
                  decoration: InputDecoration(
                    hintText: l10n.prayersSearchHint,
                    hintStyle: TextStyle(
                        color: kAppBarForeground.withValues(alpha: 0.6)),
                    border: InputBorder.none,
                  ),
                  onChanged: (_) => setState(() {}),
                )
              : Text(l10n.navPrayers),
          actions: [
            IconButton(
              tooltip:
                  _searching ? l10n.prayersSearchClose : l10n.prayersSearchOpen,
              icon: Icon(_searching ? Icons.close : Icons.search),
              onPressed: _toggleSearch,
            ),
            IconButton(
              tooltip: l10n.tooltipOpenFavorites,
              icon: const Icon(Icons.bookmarks_outlined),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PrayerFavoritesScreen(lang: _lang),
              )),
            ),
            PopupMenuButton<String>(
              initialValue: _lang,
              onSelected: (v) => setState(() => _lang = v),
              icon: const Icon(Icons.translate),
              itemBuilder: (_) => [
                for (final code in SettingsController.prayersOptions)
                  PopupMenuItem(
                      value: code,
                      child: Text(prayersLanguageLabel(l10n, code))),
              ],
            ),
          ],
          // The tabs are meaningless while searching: results span both kinds.
          bottom: _searching
              ? null
              : AppBarTabs([
                  l10n.prayersTabRules,
                  l10n.prayersTabAkathists,
                  l10n.prayersTabTropariaOfDay,
                ]),
        ),
        body: _searching
            ? _PrayerSearchResults(
                repo: _repo, lang: _lang, query: _query.text, churchSlavonic: cs)
            : TabBarView(
                children: [
                  _PrayerGroups(
                      repo: _repo, lang: _lang, kind: 'pr', churchSlavonic: cs),
                  _PrayerGroups(
                      repo: _repo, lang: _lang, kind: 'ak', churchSlavonic: cs),
                  _TropariaOfDay(repo: _repo),
                ],
              ),
      ),
    );
  }
}

/// Merges the Church Slavonic font onto the ambient text style when [cs] is set,
/// so titla and accents render — and only the font is overridden, size and
/// colour keep coming from the [ListTile] theme.
TextStyle? _csStyle(bool cs) =>
    cs ? const TextStyle(fontFamily: 'Ponomar') : null;

class _PrayerGroups extends StatelessWidget {
  final Repository repo;
  final String lang;
  final String kind;
  final bool churchSlavonic;
  const _PrayerGroups(
      {required this.repo,
      required this.lang,
      required this.kind,
      required this.churchSlavonic});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<NamedRow>>(
      future: repo.prayerGroups(lang, kind),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final groups = snap.data!;
        final base = Theme.of(context).textTheme.bodyLarge!;
        return ListTileTheme(
          data: ListTileThemeData(
            titleTextStyle: base.copyWith(
              fontSize: (base.fontSize ?? 16) * kContentFontScale,
            ),
          ),
          child: ListView(
          children: [
            for (final g in groups)
              ExpansionTile(
                title: Text(g.name, style: _csStyle(churchSlavonic)),
                children: [
                  FutureBuilder<List<NamedRow>>(
                    future: repo.prayersInGroup(lang, kind, g.uid ?? ''),
                    builder: (context, s2) {
                      final items = s2.data ?? const [];
                      return Column(
                        children: [
                          for (final p in items)
                            ListTile(
                              // Not dense: the prayer titles read at the same
                              // size as their section header, only indented.
                              contentPadding:
                                  const EdgeInsets.only(left: 32, right: 4),
                              title: Text(p.name,
                                  style: _csStyle(churchSlavonic)),
                              trailing: p.uid == null
                                  ? null
                                  : PrayerBookmarkButton(
                                      kind: kind,
                                      uid: p.uid!,
                                      name: p.name,
                                      lang: lang),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => DetailScreen(
                                    title: p.name,
                                    html: p.text ?? '',
                                    churchSlavonic: lang == 'cs',
                                    prayerUid: p.uid,
                                    prayerKind: kind,
                                    prayerLang: lang,
                                    prayerRaw: p.raw,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
          ],
          ),
        );
      },
    );
  }
}

class _TropariaOfDay extends StatelessWidget {
  final Repository repo;
  const _TropariaOfDay({required this.repo});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<NamedRow>>(
      future: repo.tropariaDaySedmits(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final rows = snap.data!;
        return ListView.separated(
          itemCount: rows.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final r = rows[i];
            return ListTile(
              title: Text(r.name),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => DetailScreen(title: r.name, html: r.text ?? ''),
              )),
            );
          },
        );
      },
    );
  }
}

/// A bookmark toggle for one prayer — filled when it is a favorite. Rebuilds on
/// [UserDataController] so it reflects a change made anywhere (the reader, the
/// favorites list) without the list around it having to rebuild.
class PrayerBookmarkButton extends StatelessWidget {
  final String kind;
  final String uid;
  final String name;
  final String lang;
  const PrayerBookmarkButton({
    super.key,
    required this.kind,
    required this.uid,
    required this.name,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: UserDataController.instance,
      builder: (context, _) {
        final fav = UserDataController.instance.isPrayerFavorite(kind, uid);
        return IconButton(
          tooltip: fav ? l10n.tooltipRemoveFavorite : l10n.tooltipAddFavorite,
          icon: Icon(fav ? Icons.bookmark : Icons.bookmark_border),
          onPressed: () => UserDataController.instance
              .togglePrayerFavorite(kind, uid, name, lang: lang),
        );
      },
    );
  }
}

/// The favorited prayers. Each row opens by uid in the reader's current prayers
/// [lang] (falling back to Russian), and carries a filled bookmark that removes
/// it. Empty until the reader bookmarks something.
class PrayerFavoritesScreen extends StatelessWidget {
  final String lang;
  const PrayerFavoritesScreen({super.key, required this.lang});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ContentScaffold(
      appBar: AppBar(title: Text(l10n.favoritesTitle)),
      body: ListenableBuilder(
        listenable: UserDataController.instance,
        builder: (context, _) {
          final favs = UserDataController.instance.prayerFavorites;
          if (favs.isEmpty) {
            return Center(child: Text(l10n.favoritesEmpty));
          }
          return ListView.separated(
            itemCount: favs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final f = favs[i];
              return ListTile(
                title: Text(f.name, style: _csStyle(f.lang == 'cs')),
                trailing: IconButton(
                  tooltip: l10n.tooltipRemoveFavorite,
                  icon: const Icon(Icons.bookmark),
                  onPressed: () => UserDataController.instance
                      .removePrayerFavorite(f.kind, f.uid),
                ),
                onTap: () => _open(context, f),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _open(BuildContext context, PrayerFavorite f) async {
    final row = await Repository.instance.prayerByUid(lang, f.kind, f.uid);
    if (row == null || !context.mounted) return;
    final resolvedLang = (row.raw['lang'] as String?) ?? lang;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => DetailScreen(
        title: row.name,
        html: row.text ?? '',
        churchSlavonic: resolvedLang == 'cs',
        prayerUid: row.uid,
        prayerKind: f.kind,
        prayerLang: resolvedLang,
        prayerRaw: row.raw,
      ),
    ));
  }
}

/// Flat search results across prayers and akathists.
///
/// Молитвослов had no search at all, though the original app puts one in this
/// screen's app bar. Results span both kinds, so they are shown as one list
/// rather than inside the tabs.
class _PrayerSearchResults extends StatelessWidget {
  final Repository repo;
  final String lang;
  final String query;
  final bool churchSlavonic;

  const _PrayerSearchResults(
      {required this.repo,
      required this.lang,
      required this.query,
      required this.churchSlavonic});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (query.trim().isEmpty) {
      return Center(child: Text(l10n.prayersSearchPrompt));
    }
    return FutureBuilder<List<NamedRow>>(
      future: repo.prayersSearch(lang, query),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final rows = snap.data!;
        if (rows.isEmpty) {
          return Center(child: Text(l10n.nothingFound));
        }
        return ListView.separated(
          itemCount: rows.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final row = rows[i];
            final kind = row.raw['kind'] as String? ?? 'pr';
            final group = row.raw['name_group'] as String?;
            return ListTile(
              title: Text(row.name, style: _csStyle(churchSlavonic)),
              subtitle: group == null || group.trim().isEmpty
                  ? null
                  : Text(group, style: _csStyle(churchSlavonic)),
              trailing: Text(
                kind == 'ak' ? l10n.prayerKindAkathist : l10n.prayerKindRule,
                style: Theme.of(context).textTheme.labelSmall,
              ),
              onTap: () async {
                final uid = row.uid;
                if (uid == null) return;
                final full = await repo.prayerByUid(lang, kind, uid);
                if (full == null || !context.mounted) return;
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => DetailScreen(
                    title: full.name,
                    html: full.text ?? '',
                    churchSlavonic: lang == 'cs',
                    prayerUid: full.uid,
                    prayerKind: kind,
                    prayerLang: lang,
                    prayerRaw: full.raw,
                  ),
                ));
              },
            );
          },
        );
      },
    );
  }
}
