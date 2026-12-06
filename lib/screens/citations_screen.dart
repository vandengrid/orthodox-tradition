import 'package:flutter/material.dart';
import '../data/repository.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../widgets/html_view.dart';
import '../widgets/max_content_width.dart';

/// Изречения Оптинских старцев — citations of the Optina elders.
class CitationsScreen extends StatelessWidget {
  const CitationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repository.instance;
    return ContentScaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).citationsTitle)),
      body: FutureBuilder<List<NamedRow>>(
        future: repo.citations(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final rows = snap.data!;
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) => Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: HtmlView(rows[i].text ?? ''),
              ),
            ),
          );
        },
      ),
    );
  }
}
