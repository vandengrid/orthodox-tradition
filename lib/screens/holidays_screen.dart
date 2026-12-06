import 'package:flutter/material.dart';
import '../theme.dart';
import '../calendar/pascha.dart';
import '../l10n/app_localizations.dart';
import '../l10n/content_l10n.dart';
import '../util/app_date.dart';
import '../widgets/max_content_width.dart';

/// Праздники — Pascha date, the Twelve Great Feasts (movable & immovable) and
/// other great feasts for a chosen year.
class HolidaysScreen extends StatefulWidget {
  const HolidaysScreen({super.key});

  @override
  State<HolidaysScreen> createState() => _HolidaysScreenState();
}

class _HolidaysScreenState extends State<HolidaysScreen> {
  int _year = DateTime.now().year;

  // Immovable feasts (new style): (month, day, name).
  static const _immovable = [
    [1, 7, 'Рождество Христово'],
    [1, 14, 'Обрезание Господне. Свт. Василия Великого'],
    [1, 19, 'Крещение Господне (Богоявление)'],
    [2, 15, 'Сретение Господне'],
    [4, 7, 'Благовещение Пресвятой Богородицы'],
    [7, 7, 'Рождество Иоанна Предтечи'],
    [7, 12, 'Святых апостолов Петра и Павла'],
    [8, 19, 'Преображение Господне'],
    [8, 28, 'Успение Пресвятой Богородицы'],
    [9, 11, 'Усекновение главы Иоанна Предтечи'],
    [9, 21, 'Рождество Пресвятой Богородицы'],
    [9, 27, 'Воздвижение Креста Господня'],
    [10, 14, 'Покров Пресвятой Богородицы'],
    [12, 4, 'Введение во храм Пресвятой Богородицы'],
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final date = AppDate.of(context);
    final content = ContentL10n.of(context);
    final movable = Pascha.movableFeasts(_year);

    final immovable = [
      for (final f in _immovable)
        _Feast(
          DateTime(_year, f[0] as int, f[1] as int),
          f[2] as String,
        ),
    ];
    final movableFeasts = [
      for (final e in movable.entries) _Feast(e.value, e.key),
    ];
    final all = [...immovable, ...movableFeasts]
      ..sort((a, b) => a.date.compareTo(b.date));

    return ContentScaffold(
      appBar: AppBar(title: Text(l10n.navHolidays)),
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
                Column(
                  children: [
                    Text('$_year',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    Text(l10n.holidaysPascha(date.dayMonth(Pascha.easter(_year))),
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
                IconButton(
                    onPressed: () => setState(() => _year++),
                    icon: const Icon(Icons.chevron_right)),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: all.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final f = all[i];
                final isPascha = f.name.startsWith('Пасха');
                return ListTile(
                  leading: Text(
                    '${f.date.day}\n${date.monthAbbrev(f.date.month)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: emphasisColor(context),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  title: Text(content.tr(f.name),
                      style: TextStyle(
                          fontWeight:
                              isPascha ? FontWeight.bold : FontWeight.normal)),
                  subtitle: Text(date.weekday(f.date)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Feast {
  final DateTime date;
  final String name;
  _Feast(this.date, this.name);
}
