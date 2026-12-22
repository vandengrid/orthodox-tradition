import 'package:flutter/material.dart';
import '../calendar/pascha.dart';
import '../data/daily_icons.dart';
import '../data/repository.dart';
import '../data/models.dart';
import '../data/readings_format.dart';
import '../calendar/fast_degree.dart';
import '../data/tropari.dart';
import '../l10n/content_l10n.dart';
import '../util/commemoration.dart';
import '../l10n/app_localizations.dart';
import '../l10n/labels.dart';
import '../router.dart';
import '../settings_controller.dart';
import '../theme.dart';
import '../util/app_date.dart';
import '../util/demo.dart';
import '../widgets/app_drawer.dart';
import '../widgets/day_night_button.dart';
import '../widgets/html_view.dart';
import '../widgets/icon_view.dart';
import '../widgets/max_content_width.dart';
import 'citations_screen.dart';
import 'detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _repo = Repository.instance;
  DateTime _date = Demo.date ?? DateTime.now();
  bool _monthView = Demo.screen == 'month';

  @override
  void initState() {
    super.initState();
    if (Demo.screen == 'prayers') {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openDemoPrayer());
    }
  }

  /// Store-screenshot demo: Morning Prayers, opened at the top.
  Future<void> _openDemoPrayer() async {
    final lang = SettingsController.instance.prayersLanguage;
    final p = await _repo.prayerByUid(lang, 'pr', Demo.morningPrayersUid);
    if (p == null || !mounted) return;
    final shown = (p.raw['lang'] as String?) ?? lang;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => DetailScreen(
        title: p.name,
        html: p.text ?? '',
        churchSlavonic: shown == 'cs',
        prayerUid: p.uid,
        prayerKind: 'pr',
        prayerLang: shown,
        prayerRaw: p.raw,
      ),
    ));
  }

  /// Both jumps leave the month grid: picking a date is asking to *see* that
  /// day, and staying in the grid made the answer invisible.
  void _goToday() => setState(() {
        _date = DateTime.now();
        _monthView = false;
      });

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2099, 12, 31),
      helpText: AppLocalizations.of(context).tooltipChooseDate,
    );
    if (picked != null) {
      setState(() {
        _date = picked;
        _monthView = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final date = AppDate.of(context);
    return ContentScaffold(
      appBar: AppBar(
        title: Text(_monthView
            ? '${date.monthName(_date.month)} ${_date.year}'
            : l10n.navCalendar),
        actions: [
          const DayNightButton(),
          IconButton(
            tooltip: l10n.tooltipToday,
            icon: const Icon(Icons.today),
            onPressed: _goToday,
          ),
          IconButton(
            tooltip: l10n.tooltipChooseDate,
            icon: const Icon(Icons.event),
            onPressed: _pickDate,
          ),
          IconButton(
            tooltip: _monthView ? l10n.viewDay : l10n.viewMonth,
            icon: Icon(_monthView ? Icons.view_day : Icons.calendar_view_month),
            onPressed: () => setState(() => _monthView = !_monthView),
          ),
        ],
      ),
      drawer: AppDrawer(onCalendar: () => setState(() => _monthView = false)),
      // Rebuilt when a setting changes (the fasting rules), so both views
      // re-query the day / month with the new choice.
      body: ListenableBuilder(
        listenable: SettingsController.instance,
        builder: (context, _) => _monthView ? _buildMonth() : _buildDay(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Day view
  // ---------------------------------------------------------------------------

  Widget _buildDay() {
    return FutureBuilder<DayInfo?>(
      future: _repo.dayInfo(_date,
          lang: Localizations.localeOf(context).languageCode,
          fastRule: SettingsController.instance.fastRule),
      builder: (context, snap) {
        final loading =
            !snap.hasData && snap.connectionState != ConnectionState.done;
        final info = snap.data;
        return Column(
          children: [
            // The header is built outside the loading branch so the date is
            // there immediately; the week and fast lines fill in with the row.
            _dayNavBar(info),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : info == null
                      ? Center(
                          child: Text(
                              AppLocalizations.of(context).noDataForDate))
                      : _DayContent(info: info, date: _date),
            ),
          ],
        );
      },
    );
  }

  /// Date header. Carries the week-and-tone line and the fast line, as in the
  /// original app, where both sit in the coloured block above the saints list
  /// rather than in cards of their own.
  Widget _dayNavBar(DayInfo? info) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final date = AppDate.of(context);
    final week = info?.week.trim() ?? '';
    final fast = info?.fast.trim() ?? '';
    // A fast day tints the header block the same soft off-pink the month grid
    // uses, composited onto the block colour so it stays opaque and elevated.
    final tint =
        info == null ? null : fastCellTint(context, info.fastDegree);
    final headerColor = tint == null
        ? scheme.surfaceContainerHighest
        : Color.alphaBlend(tint, scheme.surfaceContainerHighest);
    // Sundays are marked like the month grid: the weekday and date go red.
    final isSunday = _date.weekday == DateTime.sunday;
    final dayColor = isSunday ? liturgicalAccent(context) : null;
    return Material(
      key: const ValueKey('dayHeader'),
      color: headerColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        child: Row(
          children: [
            IconButton(
              tooltip: l10n.tooltipPreviousDay,
              icon: const Icon(Icons.chevron_left),
              // Trimmed footprint so the week-and-tone line keeps the full width
              // and does not lose its last syllable to a wrap on a phone.
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
              onPressed: () => setState(
                  () => _date = _date.subtract(const Duration(days: 1))),
            ),
            Expanded(
              child: GestureDetector(
                onTap: _pickDate,
                child: Column(
                  children: [
                    Text(date.weekdayCaps(_date),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                            color: dayColor)),
                    Text(date.full(_date),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: dayColor)),
                    Text(date.oldStyle(_date),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall),
                    if (week.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          week,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: emphasisColor(context)),
                        ),
                      ),
                    if (fast.isNotEmpty)
                      Text(
                        fast,
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: l10n.tooltipNextDay,
              icon: const Icon(Icons.chevron_right),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
              onPressed: () =>
                  setState(() => _date = _date.add(const Duration(days: 1))),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Month view
  // ---------------------------------------------------------------------------

  Future<List<MonthCell>> _monthData(DateTime date, String lang) =>
      _repo.monthCells(date.year, date.month,
          lang: lang, fastRule: SettingsController.instance.fastRule);

  /// Primary feast name for a cell: the plain-text top commemoration, or — for a
  /// movable great feast that lives in no column (Pascha, Ascension…) — its name
  /// from the Paschalion, else the week line that already carries it.
  String _feastText(MonthCell c, ContentL10n cl) {
    final t = primaryCommemoration(c.feastHtml);
    if (t.isNotEmpty) return t;
    if (c.isGreat) {
      final date = DateTime(_date.year, _date.month, c.day);
      for (final e in Pascha.movableGreatFeasts(_date.year).entries) {
        if (e.value.month == date.month && e.value.day == date.day) {
          return cl.tr(e.key);
        }
      }
      return c.week;
    }
    return '';
  }

  Widget _buildMonth() {
    final lang = Localizations.localeOf(context).languageCode;
    return FutureBuilder<List<MonthCell>>(
      future: _monthData(_date, lang),
      builder: (context, snap) {
        final cells = snap.data ?? const <MonthCell>[];
        final byDay = {for (final c in cells) c.day: c};
        return Column(
          children: [
            _monthNavBar(),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // A seven-column grid needs room for a feast name; below that
                  // the same content reads far better as a stacked agenda list.
                  final wide = constraints.maxWidth >= 560;
                  return wide
                      ? _MonthGrid(
                          date: _date, byDay: byDay, feastText: _feastText, onTap: _openDay)
                      : _MonthAgenda(
                          date: _date, cells: cells, feastText: _feastText, onTap: _openDay);
                },
              ),
            ),
            _MonthLegend(cells: cells),
          ],
        );
      },
    );
  }

  void _openDay(int day) => setState(() {
        _date = DateTime(_date.year, _date.month, day);
        _monthView = false;
      });

  Widget _monthNavBar() {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(() =>
                _date = DateTime(_date.year, _date.month - 1, 1)),
          ),
          Text('${AppDate.of(context).monthName(_date.month)} ${_date.year}',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () => setState(
                () => _date = DateTime(_date.year, _date.month + 1, 1)),
          ),
        ],
      ),
    );
  }
}

/// Old-style (Julian) day-of-month for a new-style date: −13 days, computed in
/// UTC so no daylight-saving hour can shift the day.
int _oldStyleDay(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).subtract(const Duration(days: 13)).day;

/// Subtle cell background for a fast day, ramped by strictness; null when free.
/// The same hue as the fast bar, at a low alpha so a name stays readable on top.
Color? fastCellTint(BuildContext context, FastDegree degree) {
  final bar = fastBarColor(context, degree); // alpha 0.40..1.0, or null
  if (bar == null) return null;
  final t = (bar.a - 0.40) / 0.60; // 0 (fish) .. 1 (total)
  return bar.withValues(alpha: 0.10 + 0.12 * t);
}

/// The relaxation icon the printed calendars use: a plate for fish days, a cup
/// for wine-and-oil days. Stricter days carry no icon (the tint shows the fast).
IconData? mealIcon(FastDegree degree) => switch (degree) {
      FastDegree.fish => Icons.set_meal,
      FastDegree.oil => Icons.wine_bar,
      _ => null,
    };

/// The tone fragment of a week line ("… Tone 6" / "… Глас 6-й"), for the compact
/// Sunday footer; empty if none.
String _toneFragment(String week) {
  final m = RegExp(r'(Tone \d+|Глас \d+-й)').firstMatch(week);
  return m?.group(0) ?? '';
}

/// The seven-column month grid, for wide layouts. Fills the available height so
/// it reads like a wall calendar rather than a fixed-aspect block.
class _MonthGrid extends StatelessWidget {
  final DateTime date;
  final Map<int, MonthCell> byDay;
  final String Function(MonthCell, ContentL10n) feastText;
  final void Function(int) onTap;
  const _MonthGrid(
      {required this.date,
      required this.byDay,
      required this.feastText,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final first = DateTime(date.year, date.month, 1);
    final daysInMonth = DateTime(date.year, date.month + 1, 0).day;
    final leading = first.weekday - 1; // Monday-based
    final rows = ((leading + daysInMonth) / 7).ceil();
    final today = DateTime.now();
    return Column(
      children: [
        Row(
          children: [
            for (final w in AppDate.of(context).weekdayShort)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(w,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 12)),
                ),
              ),
          ],
        ),
        Expanded(
          child: Column(
            children: [
              for (var r = 0; r < rows; r++)
                Expanded(
                  child: Row(
                    children: [
                      for (var c = 0; c < 7; c++)
                        Expanded(
                          child: Builder(builder: (context) {
                            final day = r * 7 + c - leading + 1;
                            if (day < 1 || day > daysInMonth) {
                              return const SizedBox();
                            }
                            final cellDate =
                                DateTime(date.year, date.month, day);
                            final isToday = today.year == date.year &&
                                today.month == date.month &&
                                today.day == day;
                            return _GridCell(
                              date: cellDate,
                              cell: byDay[day],
                              isToday: isToday,
                              feastText: feastText,
                              onTap: onTap,
                            );
                          }),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GridCell extends StatelessWidget {
  final DateTime date;
  final MonthCell? cell;
  final bool isToday;
  final String Function(MonthCell, ContentL10n) feastText;
  final void Function(int) onTap;
  const _GridCell(
      {required this.date,
      required this.cell,
      required this.isToday,
      required this.feastText,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = liturgicalAccent(context);
    final great = cell?.isGreat ?? false;
    final sunday = cell?.isSunday ?? (date.weekday == DateTime.sunday);
    final degree = cell?.fast.degree ?? FastDegree.none;
    final feast = cell == null ? '' : feastText(cell!, ContentL10n.of(context));
    final dayColor = (sunday || great) ? accent : scheme.onSurface;
    final icon = mealIcon(degree);
    // Nested, not either/or: a great feast can also be today (7/19 January,
    // 28 August). The outer ring means "great feast"; the inner fill + thin
    // outline mean "today". Today's fill wins over the fast tint on that one day.
    return InkWell(
      key: ValueKey('mday-${date.day}'),
      onTap: () => onTap(date.day),
      child: Container(
        margin: const EdgeInsets.all(1.5),
        decoration: great
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: greatFeastRingColor(context),
                    width: kGreatFeastRingWidth),
              )
            : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          decoration: BoxDecoration(
            color: isToday
                ? todayCellColor(context)
                : fastCellTint(context, degree),
            borderRadius: BorderRadius.circular(6),
            border: isToday
                ? Border.all(
                    color: todayCellBorderColor(context),
                    width: kTodayBorderWidth)
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            Row(
              children: [
                Text('${date.day}',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: (great || sunday)
                            ? FontWeight.bold
                            : FontWeight.w500,
                        color: dayColor)),
                const Spacer(),
                if (icon != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 3),
                    child: Icon(icon, size: 12, color: accent),
                  ),
                Text('${_oldStyleDay(date)}',
                    style: TextStyle(
                        fontSize: 10, color: scheme.onSurfaceVariant)),
              ],
            ),
            const SizedBox(height: 1),
            Expanded(
              child: Text(
                feast,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 10.5,
                    height: 1.15,
                    color: great ? accent : scheme.onSurface,
                    fontWeight: great ? FontWeight.bold : FontWeight.normal),
              ),
            ),
            if (sunday && cell != null && cell!.week.isNotEmpty)
              Text(_toneFragment(cell!.week),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 9.5, color: scheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The month as a stacked agenda list, for narrow (phone) layouts, where a
/// seven-column grid has no room for a feast name.
class _MonthAgenda extends StatelessWidget {
  final DateTime date;
  final List<MonthCell> cells;
  final String Function(MonthCell, ContentL10n) feastText;
  final void Function(int) onTap;
  const _MonthAgenda(
      {required this.date,
      required this.cells,
      required this.feastText,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: cells.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final cell = cells[i];
        final d = DateTime(date.year, date.month, cell.day);
        final isToday = today.year == date.year &&
            today.month == date.month &&
            today.day == cell.day;
        return _AgendaRow(
            date: d, cell: cell, isToday: isToday, feastText: feastText, onTap: onTap);
      },
    );
  }
}

class _AgendaRow extends StatelessWidget {
  final DateTime date;
  final MonthCell cell;
  final bool isToday;
  final String Function(MonthCell, ContentL10n) feastText;
  final void Function(int) onTap;
  const _AgendaRow(
      {required this.date,
      required this.cell,
      required this.isToday,
      required this.feastText,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = liturgicalAccent(context);
    final l10n = AppLocalizations.of(context);
    final red = cell.isSunday || cell.isGreat;
    final feast = feastText(cell, ContentL10n.of(context));
    final icon = mealIcon(cell.fast.degree);
    final weekdayShort = AppDate.of(context).weekdayShort[date.weekday - 1];
    return InkWell(
      onTap: () => onTap(cell.day),
      child: Container(
        color: isToday ? todayCellColor(context) : fastCellTint(context, cell.fast.degree),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 42,
              child: Column(
                children: [
                  Text(weekdayShort,
                      style: TextStyle(
                          fontSize: 11, color: scheme.onSurfaceVariant)),
                  Text('${date.day}',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight:
                              cell.isGreat ? FontWeight.bold : FontWeight.w500,
                          color: red ? accent : scheme.onSurface,
                          height: 1.0)),
                  Text(
                      '${_oldStyleDay(date)} ${Localizations.localeOf(context).languageCode == 'en' ? 'O.S.' : 'ст.ст.'}',
                      style: TextStyle(
                          fontSize: 9, color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (cell.isGreat || cell.isSunday)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(cell.week,
                          style: TextStyle(
                              fontSize: 11.5,
                              color: accent,
                              fontWeight: FontWeight.w600)),
                    ),
                  if (feast.isNotEmpty)
                    Text(feast,
                        style: TextStyle(
                            fontSize: 13,
                            height: 1.2,
                            color: cell.isGreat ? accent : scheme.onSurface,
                            fontWeight: cell.isGreat
                                ? FontWeight.bold
                                : FontWeight.normal)),
                ],
              ),
            ),
            if (cell.fast.degree.isFast) ...[
              const SizedBox(width: 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon ?? Icons.circle,
                      size: icon != null ? 18 : 8, color: accent),
                  const SizedBox(height: 2),
                  Text(fastDegreeLabel(l10n, cell.fast.degree),
                      style: TextStyle(fontSize: 9, color: scheme.onSurfaceVariant)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Explains the marks the grid and agenda make, and only those.
class _MonthLegend extends StatelessWidget {
  final List<MonthCell> cells;
  const _MonthLegend({required this.cells});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Wrap(
        spacing: 16,
        runSpacing: 4,
        children: [
          _entry(context,
              swatch: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                      color: greatFeastRingColor(context),
                      width: kGreatFeastRingWidth),
                ),
              ),
              label: l10n.legendGreatFeast),
          _entry(context,
              swatch: Text('7',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: liturgicalAccent(context))),
              label: l10n.legendSunday),
          _entry(context,
              swatch: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: todayCellColor(context),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                      color: todayCellBorderColor(context),
                      width: kTodayBorderWidth),
                ),
              ),
              label: l10n.legendToday),
          // Only the degrees this month contains, mildest first — a tinted swatch
          // that matches the cell background, with the meal icon where there is one.
          for (final degree in _degreesPresent)
            _entry(context,
                swatch: Container(
                  width: 16,
                  height: 16,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: fastCellTint(context, degree),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: mealIcon(degree) == null
                      ? null
                      : Icon(mealIcon(degree),
                          size: 11, color: liturgicalAccent(context)),
                ),
                label: fastDegreeLabel(l10n, degree)),
        ],
      ),
    );
  }

  List<FastDegree> get _degreesPresent {
    final present = cells
        .map((c) => c.fast.degree)
        .where((d) => d.isFast)
        .toSet()
        .toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    return present;
  }

  Widget _entry(BuildContext context,
          {required Widget swatch, required String label}) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          swatch,
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      );
}

/// Scrollable detail of a single day.
///
/// Shape follows the original app: the saints and feasts of the day are shown
/// outright, and everything else is a collapsed section. Opening a section gives
/// links rather than the full text — a day's troparia alone run to 6,000
/// characters, and inlining all of them buried the saints list under a wall of
/// text that has to be scrolled past every single day.
///
/// The one exception is Мысли свт. Феофана Затворника, which is short and is the
/// day's reading, so it opens in place.
/// The store-screenshot demo opens the icon of the day once.
bool _demoIconShown = false;

class _DayContent extends StatelessWidget {
  final DayInfo info;
  final DateTime date;
  const _DayContent({required this.info, required this.date});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sections = <Widget>[];

    // Праздники и святые — the day itself, always open.
    final holidays = <String>[
      if (info.hasGreat) info.greatClean,
      if (info.hasBig) info.bigClean,
      if (info.hasHoliday) info.holidayClean,
      if (info.hasIcon) info.iconClean,
    ];
    if (holidays.isNotEmpty) {
      sections.add(_card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: HtmlView(holidays.join('<br>')),
        ),
      ));
    }

    // Икона дня — the day's icon (feast / Theotokos / All-Saints fallback),
    // second, right after the day's saints and feasts.
    sections.add(_iconOfDay(context, l10n));

    if (info.hasReadings) {
      sections.add(_collapsed(
        context,
        title: l10n.sectionReadings,
        initiallyExpanded: Demo.expandReadings,
        // Already anchor markup in the database; each citation opens the text.
        // Shown without the duplicate meal-rule line, and with the citations in
        // the interface language (the links' hrefs stay as stored).
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: HtmlView(ReadingsFormat.forDisplay(info.readingsClean,
                lang: Localizations.localeOf(context).languageCode)),
          ),
        ],
      ));
    }

    final troparia = Tropari.split(info.tropariaClean);
    if (troparia.isNotEmpty) {
      sections.add(_collapsed(
        context,
        title: l10n.sectionTroparia,
        children: [
          if (troparia.length > 1)
            _link(
              context,
              label: l10n.allTroparia,
              onTap: () => _push(
                context,
                DetailScreen(
                  title: l10n.sectionTroparia,
                  subtitle: AppDate.of(context).full(date),
                  html: troparia.map(Tropari.toHtml).join('<br><br>'),
                ),
              ),
            ),
          for (final section in troparia)
            _link(
              context,
              label: section.title,
              onTap: () => _push(
                context,
                DetailScreen(
                  title: section.title,
                  html: Tropari.toHtml(section, includeTitle: false),
                ),
              ),
            ),
        ],
      ));
    }

    if (info.hasPrayers) {
      sections.add(_collapsed(
        context,
        title: l10n.sectionDayPrayers,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: HtmlView(info.prayersClean),
          ),
        ],
      ));
    }

    if (info.feofanId > 0) {
      sections.add(_collapsed(
        context,
        title: l10n.sectionFeofan,
        children: [
          // The one section shown in full rather than as a link. Loaded when the
          // section is opened, so a day view never reads it needlessly.
          FutureBuilder<NamedRow?>(
            future: Repository.instance.feofan(info.feofanId),
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final row = snap.data;
              if (row == null) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text(l10n.textUnavailable),
                );
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (row.name.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(row.name,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(color: emphasisColor(context))),
                      ),
                    HtmlView(row.text ?? ''),
                  ],
                ),
              );
            },
          ),
        ],
      ));
    }

    // Изречения Оптинских старцев — shown in full, like the Феофан section, and
    // like the original app's day page.
    sections.add(_collapsed(
      context,
      title: l10n.sectionOptina,
      children: [
        FutureBuilder<NamedRow?>(
          future: Repository.instance.citationForDate(date),
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final row = snap.data;
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: row == null
                  ? Text(l10n.citationUnavailable)
                  : HtmlView(row.text ?? ''),
            );
          },
        ),
        // The drawer no longer carries "Изречения старцев", so this is the way
        // to the full collection.
        _link(
          context,
          label: l10n.allOptina,
          onTap: () => _push(context, const CitationsScreen()),
        ),
      ],
    ));

    return ListView(
      padding: const EdgeInsets.all(12),
      children: sections,
    );
  }

  /// The day's icon, captioned with its name and provenance in the interface
  /// language, tappable to a larger view. See [iconForDay] for the selection.
  Widget _iconOfDay(BuildContext context, AppLocalizations l10n) {
    final lang = Localizations.localeOf(context).languageCode == 'en' ? 'en' : 'ru';
    // A movable Great Feast (Pascha, Palm Sunday, Ascension, Pentecost) lives in
    // no data_calendar column; resolve today's from the Paschalion so its icon
    // always wins on the feast day.
    var movableFeast = '';
    for (final e in Pascha.movableGreatFeasts(date.year).entries) {
      if (e.value.month == date.month && e.value.day == date.day) {
        movableFeast = e.key;
        break;
      }
    }
    final icon = iconForDay(date.month, date.day,
        movableFeast: movableFeast,
        bigHoliday: info.bigHolidayRu,
        iconHoliday: info.iconHolidayRu,
        holiday: info.holidayRu);
    // The activity-run id whose description this icon opens (a saint or a
    // Theotokos icon). Null for a feast day, which has no per-saint page.
    final detailId = activityIdForDay(date.month, date.day,
        movableFeast: movableFeast,
        bigHoliday: info.bigHolidayRu,
        iconHoliday: info.iconHolidayRu,
        holiday: info.holidayRu);
    final theme = Theme.of(context);
    if (Demo.screen == 'icon' && !_demoIconShown) {
      _demoIconShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) showIconDialog(context, icon, lang);
      });
    }
    return _card(
      child: InkWell(
        onTap: () => showIconDialog(context, icon, lang,
            onReadMore: detailId == null
                ? null
                : () => ActivityRouter.open(context,
                    'activity-run://DescriptionHolyActivityHost?id=$detailId')),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Image.asset(icon.asset, width: 76, height: 76, fit: BoxFit.contain),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.iconOfDaySection.toUpperCase(),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: emphasisColor(context),
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        )),
                    const SizedBox(height: 4),
                    Text(icon.name(lang),
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text('${icon.author(lang)} · ${icon.date(lang)}',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: emphasisColor(context))),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: emphasisColor(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card({required Widget child}) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        child: child,
      );

  /// A section that starts closed.
  Widget _collapsed(BuildContext context,
          {required String title,
          required List<Widget> children,
          bool initiallyExpanded = false}) =>
      _card(
        child: ExpansionTile(
          title: Text(title,
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          // Starts closed: the behaviour the section exists to have (the
          // store-screenshot demo opens the readings).
          initiallyExpanded: initiallyExpanded,
          shape: const Border(),
          collapsedShape: const Border(),
          childrenPadding: EdgeInsets.zero,
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      );

  /// A bulleted, tappable row styled like the in-content links.
  Widget _link(BuildContext context,
          {required String label, required VoidCallback onTap}) =>
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('• '),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    decoration: TextDecoration.underline,
                    decorationColor: emphasisColor(context),
                    color: emphasisColor(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  void _push(BuildContext context, Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
}
