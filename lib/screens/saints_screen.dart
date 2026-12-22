import 'package:flutter/material.dart';
import '../data/repository.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../router.dart';
import '../widgets/max_content_width.dart';

/// Месяцеслов — searchable list of saints' lives (description_holiday).
class SaintsScreen extends StatefulWidget {
  const SaintsScreen({super.key});

  @override
  State<SaintsScreen> createState() => _SaintsScreenState();
}

class _SaintsScreenState extends State<SaintsScreen> {
  final _repo = Repository.instance;
  final _controller = TextEditingController();
  Future<List<NamedRow>>? _future;
  String _lang = 'ru';

  /// Entries show in the interface language where they are translated (the
  /// rest stay Russian), so the list follows a language change.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = Localizations.localeOf(context).languageCode;
    if (_future == null || lang != _lang) {
      _lang = lang;
      _future = _load(_controller.text);
    }
  }

  Future<List<NamedRow>> _load(String q) => q.trim().isEmpty
      ? _repo.allSaints(lang: _lang)
      : _repo.saintsSearch(q, lang: _lang);

  void _search(String q) {
    // A block body: an arrow would return the Future from the setState
    // callback, which debug builds reject (and the list would not update).
    final future = _load(q);
    setState(() {
      _future = future;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ContentScaffold(
      appBar: AppBar(title: Text(l10n.navMenologion)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              controller: _controller,
              onChanged: _search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: l10n.saintsSearchHint,
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _controller.clear();
                    _search('');
                  },
                ),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<NamedRow>>(
              future: _future!,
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
                    final r = rows[i];
                    return ListTile(
                      title: Text(r.name),
                      subtitle: r.raw['name_title'] != null
                          ? Text(r.raw['name_title'] as String)
                          : null,
                      onTap: () => ActivityRouter.open(context,
                          'activity-run://DescriptionHolyActivityHost?id=${r.id}'),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
