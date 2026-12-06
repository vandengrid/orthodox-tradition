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
  late Future<List<NamedRow>> _future = _repo.allSaints();

  void _search(String q) {
    setState(() {
      _future = q.trim().isEmpty ? _repo.allSaints() : _repo.saintsSearch(q);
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
              future: _future,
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
