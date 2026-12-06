import 'package:flutter/material.dart';
import '../theme.dart';
import '../calendar/pascha.dart';
import '../l10n/app_localizations.dart';
import '../l10n/content_l10n.dart';
import '../util/app_date.dart';
import '../widgets/max_content_width.dart';

/// Дни поминовения усопших — days of special remembrance for a chosen year.
/// Most are movable (relative to Pascha); a couple are fixed.
class SoulsScreen extends StatefulWidget {
  const SoulsScreen({super.key});

  @override
  State<SoulsScreen> createState() => _SoulsScreenState();
}

class _SoulsScreenState extends State<SoulsScreen> {
  int _year = DateTime.now().year;

  List<MapEntry<DateTime, String>> _days() {
    final p = Pascha.easter(_year);
    DateTime off(int d) => p.add(Duration(days: d));

    // Dimitriev parents' Saturday — Saturday on/before 8 November (new style).
    var sat = DateTime(_year, 11, 8);
    while (sat.weekday != DateTime.saturday) {
      sat = sat.subtract(const Duration(days: 1));
    }

    final days = <MapEntry<DateTime, String>>[
      MapEntry(off(-57), 'Вселенская родительская (мясопустная) суббота'),
      MapEntry(off(-36), 'Суббота 2-й седмицы Великого поста'),
      MapEntry(off(-29), 'Суббота 3-й седмицы Великого поста'),
      MapEntry(off(-22), 'Суббота 4-й седмицы Великого поста'),
      MapEntry(off(9), 'Радоница'),
      MapEntry(DateTime(_year, 5, 9), 'Поминовение усопших воинов'),
      MapEntry(off(48), 'Троицкая родительская суббота'),
      MapEntry(sat, 'Димитриевская родительская суббота'),
    ];
    days.sort((a, b) => a.key.compareTo(b.key));
    return days;
  }

  @override
  Widget build(BuildContext context) {
    final days = _days();
    final l10n = AppLocalizations.of(context);
    final date = AppDate.of(context);
    final content = ContentL10n.of(context);
    return ContentScaffold(
      appBar: AppBar(title: Text(l10n.navRemembrance)),
      body: Column(
        children: [
          Material(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                    onPressed: () => setState(() => _year--),
                    icon: const Icon(Icons.chevron_left)),
                Text('$_year',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                IconButton(
                    onPressed: () => setState(() => _year++),
                    icon: const Icon(Icons.chevron_right)),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: days.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final d = days[i];
                return ListTile(
                  leading: Text(
                    '${d.key.day}\n${date.monthAbbrev(d.key.month)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: emphasisColor(context),
                        fontWeight: FontWeight.bold),
                  ),
                  title: Text(content.tr(d.value)),
                  subtitle: Text(date.weekday(d.key)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
