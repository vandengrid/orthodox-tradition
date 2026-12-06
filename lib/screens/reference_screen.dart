import 'package:flutter/material.dart';
import '../data/repository.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import 'detail_screen.dart';
import '../widgets/max_content_width.dart';

/// Справочник — dictionary of Orthodox terms (termin_description).
class ReferenceScreen extends StatefulWidget {
  const ReferenceScreen({super.key});

  @override
  State<ReferenceScreen> createState() => _ReferenceScreenState();
}

class _ReferenceScreenState extends State<ReferenceScreen> {
  final _repo = Repository.instance;
  final _controller = TextEditingController();
  late Future<List<NamedRow>> _future = _repo.dictionaryTerms();

  void _search(String q) => setState(() {
        _future =
            q.trim().isEmpty ? _repo.dictionaryTerms() : _repo.dictionarySearch(q);
      });

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ContentScaffold(
      appBar: AppBar(title: Text(l10n.navReference)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              controller: _controller,
              onChanged: _search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: l10n.referenceSearchHint,
                border: const OutlineInputBorder(),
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
                return ListView.separated(
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final r = rows[i];
                    return ListTile(
                      title: Text(r.name),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) =>
                            DetailScreen(title: r.name, html: r.text ?? ''),
                      )),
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
