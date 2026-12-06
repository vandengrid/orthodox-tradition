import 'package:flutter/material.dart';
import '../data/repository.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import 'detail_screen.dart';
import '../widgets/max_content_width.dart';
import '../widgets/app_bar_tabs.dart';

/// Посты — multi-day fasts, one-day fasts, and fast-free weeks (седмицы).
class PostsScreen extends StatelessWidget {
  const PostsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repository.instance;
    final l10n = AppLocalizations.of(context);
    return DefaultTabController(
      length: 3,
      child: ContentScaffold(
        appBar: AppBar(
          title: Text(l10n.navFasts),
          bottom: AppBarTabs([
            l10n.postsTabMultiday,
            l10n.postsTabOneday,
            l10n.postsTabSedmitsy,
          ]),
        ),
        body: TabBarView(
          children: [
            _PostList(future: repo.multidayPosts()),
            _PostList(future: repo.onedayPosts()),
            _PostList(future: repo.sedmitsaPosts()),
          ],
        ),
      ),
    );
  }
}

class _PostList extends StatelessWidget {
  final Future<List<NamedRow>> future;
  const _PostList({required this.future});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<NamedRow>>(
      future: future,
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
