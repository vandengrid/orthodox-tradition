// End-to-end rendering of the calendar against the real bundled database.
//
// This is the only test that drives a production screen with production data, so
// it catches wiring faults a themed stand-in cannot. It asserts structure rather
// than pixels: both views depend on today's date, so a golden here would change
// every day.
//
// The database is inflated from the shipped asset into a temp directory (see
// `support/test_database.dart`) so this never depends on machine state and never
// skips.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/repository.dart';
import 'package:orthodox_way/screens/home_screen.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/util/ru_date.dart';
import 'package:orthodox_way/widgets/max_content_width.dart';

import 'support/l10n.dart';
import 'support/test_database.dart';

const Size _desktop = Size(1500, 950);

/// Every [BoxDecoration] on the decorated `Container`s inside the month-grid
/// cell for [day].
///
/// Scoped to the cell's own keyed `InkWell` (`mday-<day>`), so the legend's
/// swatches and other cells can never satisfy an assertion about this cell — the
/// legend is a separate widget, and asserting its strings is exactly how the
/// previous version of this test managed to pass with both grid marks deleted.
List<BoxDecoration> _cellDecorations(WidgetTester tester, int day) {
  final containers = find.descendant(
    of: find.byKey(ValueKey('mday-$day')),
    matching: find.byWidgetPredicate(
        (w) => w is Container && w.decoration is BoxDecoration),
  );
  return tester
      .widgetList<Container>(containers)
      .map((c) => c.decoration! as BoxDecoration)
      .toList();
}

/// Pumps with the real event loop running: sqlite I/O does not complete under
/// the fake async clock that [WidgetTester.pumpAndSettle] uses.
Future<void> _settleWithIo(WidgetTester tester, {int rounds = 20}) async {
  for (var i = 0; i < rounds; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await tester.pump();
  }
}

void main() {
  // Resolved up front: awaiting sqlite from inside a widget-test body would
  // deadlock, because that body runs under FakeAsync and the I/O never
  // completes there.
  late Map<int, int> currentMonthLevels;

  setUpAll(() async {
    await TestDatabase.open();
    final now = DateTime.now();
    currentMonthLevels =
        await Repository.instance.monthHolidayLevels(now.year, now.month);
  });

  Future<void> pumpHome(WidgetTester tester, Brightness brightness) async {
    tester.view.physicalSize = _desktop;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode:
          brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
      localizationsDelegates: testL10nDelegates,
      supportedLocales: testSupportedLocales,
      locale: testLocale,
      home: const HomeScreen(),
    ));
    await _settleWithIo(tester);
  }

  group('calendar against the real database', () {
    for (final brightness in Brightness.values) {
      testWidgets('day view renders real content (${brightness.name})',
          (tester) async {
        await tester.runAsync(() async {
          await pumpHome(tester, brightness);
        });

        // The exact formatted date, not a substring: the previous version
        // matched `textContaining('20')`, which the "2026" in the year satisfied
        // and which would keep passing until 2100 even against garbage.
        expect(find.text(RuDate.full(DateTime.now())), findsOneWidget);
        expect(find.text(RuDate.weekdayCaps(DateTime.now())), findsOneWidget);
        expect(find.text('Нет данных на эту дату.'), findsNothing);

        // Real day rows always carry at least the week-and-tone line, so an
        // empty body would mean the repository handed back nothing usable.
        expect(find.byType(Card), findsWidgets);
        expect(tester.takeException(), isNull);
      });

      testWidgets('month view marks great feasts and today '
          '(${brightness.name})', (tester) async {
        await tester.runAsync(() async {
          await pumpHome(tester, brightness);
          await tester.tap(find.byTooltip('Месяц'));
          await _settleWithIo(tester);
        });

        for (final short in const ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс']) {
          expect(find.text(short), findsOneWidget);
        }

        // Every day of the current month is drawn. `findsWidgets` rather than
        // `findsOneWidget` because the Воскресенье legend swatch is a Text('7')
        // and collides with day 7.
        final now = DateTime.now();
        final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
        for (var d = 1; d <= daysInMonth; d++) {
          expect(find.text('$d'), findsWidgets,
              reason: 'day $d missing from the grid');
        }

        // The marks themselves, read off the grid cells rather than the legend.
        final context = tester.element(find.byType(HomeScreen));

        // Today: fill *and* outline. The fill alone is ~1.25:1 against the
        // surface, so it is not a findable marker on its own.
        final todayDecorations = _cellDecorations(tester, now.day);
        expect(todayDecorations.any((d) => d.color == todayCellColor(context)),
            isTrue, reason: "today's cell must carry the fill");
        expect(
            todayDecorations.any((d) =>
                d.border != null &&
                d.border!.top.color == todayCellBorderColor(context)),
            isTrue,
            reason: "today's cell must also carry its outline");

        // Great feasts: the ring, asserted against the levels the repository
        // actually returns rather than a hardcoded date. Deleting the ring from
        // the grid used to leave all tests green, because the legend still drew
        // one.
        final levels = currentMonthLevels;
        final greatDays = levels.entries
            .where((e) => e.value == 2 && e.key <= daysInMonth)
            .map((e) => e.key)
            .toList();
        for (final day in greatDays) {
          expect(
              _cellDecorations(tester, day).any((d) =>
                  d.border != null &&
                  d.border!.top.color == greatFeastRingColor(context) &&
                  d.border!.top.width == kGreatFeastRingWidth),
              isTrue,
              reason: 'day $day is a great feast and must carry the ring');
        }
        // And an ordinary day must carry neither the great-feast ring nor the
        // today outline — otherwise "any border anywhere" would satisfy the loop
        // above. (A fast day legitimately carries a background tint now, so the
        // assertion is specifically about the two *border* marks, not any fill.)
        final ordinary = List.generate(daysInMonth, (i) => i + 1).firstWhere(
            (d) => levels[d] != 2 && d != now.day,
            orElse: () => -1);
        if (ordinary > 0) {
          final marks = _cellDecorations(tester, ordinary)
              .where((d) => d.border != null)
              .map((d) => d.border!.top.color);
          expect(marks.contains(greatFeastRingColor(context)), isFalse,
              reason: 'ordinary day $ordinary must not carry the great ring');
          expect(marks.contains(todayCellBorderColor(context)), isFalse,
              reason: 'ordinary day $ordinary must not carry the today outline');
        }

        expect(find.text('Великий праздник'), findsOneWidget);
        expect(find.text('Сегодня'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('content is capped and centred on a wide window',
        (tester) async {
      await tester.runAsync(() async {
        await pumpHome(tester, Brightness.light);
      });

      final body = tester.getRect(find.byType(MaxContentWidth));
      final content = tester.getRect(find
          .descendant(
              of: find.byType(MaxContentWidth), matching: find.byType(ListView))
          .first);

      expect(body.width, _desktop.width);
      expect(content.width, lessThanOrEqualTo(kMaxContentWidth));
      expect(content.left - body.left,
          moreOrLessEquals(body.right - content.right, epsilon: 0.5));
    });
  });
}
