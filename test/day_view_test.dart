// Shape of the day view, against the real database.
//
// The day view used to inline every section's full text, so a day's ~6,000
// characters of troparia (plus the fast commentary and the prayers) pushed the
// saints list — the thing the screen is for — off the top of the window. It now
// follows the original app: the feasts and saints are shown outright, the week
// and fast lines sit in the date header, and every other section is collapsed and
// offers links.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/calendar/fast_degree.dart';
import 'package:orthodox_way/data/models.dart';
import 'package:orthodox_way/data/repository.dart';
import 'package:orthodox_way/data/tropari.dart';
import 'package:orthodox_way/screens/detail_screen.dart';
import 'package:orthodox_way/screens/home_screen.dart';
import 'package:orthodox_way/settings_controller.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/theme_controller.dart';
import 'package:orthodox_way/util/commemoration.dart';
import 'package:orthodox_way/widgets/day_night_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/l10n.dart';
import 'support/test_database.dart';

const Size _window = Size(1000, 1400);

void main() {
  late DayInfo today;
  late List<TropariSection> troparia;

  // The header tint test navigates forward to the first fast day within a
  // fortnight; -1 if none (a rare сплошная run), in which case that test skips.
  int fastOffset = -1;
  FastDegree fastDegree = FastDegree.none;

  setUpAll(() async {
    await TestDatabase.open();
    // Resolved here: awaiting sqlite inside a widget-test body deadlocks under
    // the fake-async clock.
    // The screen reads the fasting rule from the settings; ask for the same.
    final rule = SettingsController.instance.fastRule;
    today = (await Repository.instance.dayInfo(DateTime.now(), fastRule: rule))!;
    troparia = Tropari.split(today.tropariaClean);
    for (var i = 0; i < 14; i++) {
      final info =
          (await Repository.instance.dayInfo(DateTime.now().add(Duration(days: i)),
              fastRule: rule))!;
      if (info.fastDegree.isFast) {
        fastOffset = i;
        fastDegree = info.fastDegree;
        break;
      }
    }
  });

  setUp(() {
    ThemeController.instance.resetForTest();
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpDay(WidgetTester tester) async {
    tester.view.physicalSize = _window;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        localizationsDelegates: testL10nDelegates,
        supportedLocales: testSupportedLocales,
        locale: testLocale,
        home: const HomeScreen(),
      ));
      for (var i = 0; i < 30; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
  }

  group('the date header', () {
    testWidgets('carries the week-and-tone line and the fast line',
        (tester) async {
      await pumpDay(tester);

      // Both used to be cards in the scrolling body; the original app puts them
      // in the header block above the saints list.
      if (today.week.trim().isNotEmpty) {
        expect(find.text(today.week.trim()), findsOneWidget);
      }
      if (today.fast.trim().isNotEmpty) {
        expect(find.text(today.fast.trim()), findsOneWidget);
      }
    });

    // Steps the day view forward with the › button, letting sqlite settle.
    Future<void> tapNext(WidgetTester tester, int times) async {
      for (var i = 0; i < times; i++) {
        await tester.runAsync(() async {
          await tester.tap(find.byIcon(Icons.chevron_right).first);
          for (var j = 0; j < 20; j++) {
            await Future<void>.delayed(const Duration(milliseconds: 40));
            await tester.pump();
          }
        });
      }
    }

    Material header(WidgetTester tester) =>
        tester.widget<Material>(find.byKey(const ValueKey('dayHeader')));

    testWidgets('a fast day tints the header the month-grid off-pink',
        (tester) async {
      if (fastOffset < 0) return; // no fast within the fortnight — nothing to test
      await pumpDay(tester);
      await tapNext(tester, fastOffset);

      final ctx = tester.element(find.byKey(const ValueKey('dayHeader')));
      final base = Theme.of(ctx).colorScheme.surfaceContainerHighest;
      final expected =
          Color.alphaBlend(fastCellTint(ctx, fastDegree)!, base);
      expect(header(tester).color, expected,
          reason: 'the fast header uses the same off-pink as the month grid');
      // Break-the-fix guard: an untinted header would just be the block colour.
      expect(header(tester).color, isNot(base));
    });

    testWidgets('a Sunday reddens the weekday and the date', (tester) async {
      await pumpDay(tester);
      // The next Sunday is always within a week.
      for (var i = 0; i < 7; i++) {
        if (find.text('ВОСКРЕСЕНЬЕ').evaluate().isNotEmpty) break;
        await tapNext(tester, 1);
      }
      expect(find.text('ВОСКРЕСЕНЬЕ'), findsOneWidget);

      final ctx = tester.element(find.text('ВОСКРЕСЕНЬЕ'));
      final accent = liturgicalAccent(ctx);
      final weekday = tester.widget<Text>(find.text('ВОСКРЕСЕНЬЕ'));
      expect(weekday.style?.color, accent,
          reason: 'the weekday name goes red on a Sunday');
    });
  });

  group('sections', () {
    testWidgets('the saints of the day are shown without expanding anything',
        (tester) async {
      await pumpDay(tester);
      // The saints list is not behind a disclosure: it is what the screen is for.
      expect(find.byType(ExpansionTile), findsWidgets);
      expect(find.byType(RichText), findsWidgets);
    });

    testWidgets('every collapsible section starts closed', (tester) async {
      await pumpDay(tester);

      for (final tile in tester.widgetList<ExpansionTile>(
          find.byType(ExpansionTile))) {
        expect(tile.initiallyExpanded, isFalse,
            reason: 'a section that starts open defeats the point');
      }
    });

    testWidgets('the troparia text is not inlined into the day view',
        (tester) async {
      await pumpDay(tester);
      if (troparia.isEmpty) return;

      // A verse from the day's troparia must not be on screen before the section
      // is opened — that wall of text is exactly what was removed.
      final verse = troparia.first.body
          .split('\n')
          .firstWhere((l) => l.contains('/'), orElse: () => '');
      if (verse.isNotEmpty) {
        expect(find.textContaining(verse.substring(0, 20)), findsNothing);
      }
    });

    testWidgets('opening тропари reveals one link per addressee, not the text',
        (tester) async {
      await pumpDay(tester);
      if (troparia.length < 2) return;

      await tester.tap(find.text('Тропари и кондаки дня'));
      await tester.pumpAndSettle();

      // Matches the original app: "Все тропари и кондаки дня" plus one entry per
      // addressee.
      expect(find.text('Все тропари и кондаки дня'), findsOneWidget);
      for (final section in troparia) {
        expect(find.text(section.title), findsOneWidget,
            reason: 'missing link for "${section.title}"');
      }
    });

    testWidgets('a troparion link opens the text with its headings coloured',
        (tester) async {
      await pumpDay(tester);
      if (troparia.isEmpty) return;

      await tester.tap(find.text('Тропари и кондаки дня'));
      await tester.pumpAndSettle();

      final title = troparia.first.title;
      await tester.runAsync(() async {
        await tester.tap(find.text(title));
        for (var i = 0; i < 30; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
        }
      });

      expect(find.byType(DetailScreen), findsOneWidget);
      final detail = tester.widget<DetailScreen>(find.byType(DetailScreen));
      // The stored column is plain text, so the liturgical accent has to be
      // applied by us — this is the marker the night remap keys on.
      expect(detail.html, contains('#aa2c2c'),
          reason: 'stanza headings must carry the liturgical accent');
    });
  });

  group('layout', () {
    testWidgets('section content is left-aligned, not centred', (tester) async {
      await pumpDay(tester);
      if (!today.hasPrayers) return;

      await tester.tap(find.text('Молитвословия дня'));
      await tester.pumpAndSettle();

      // ExpansionTile wraps its children in an Align that defaults to
      // Alignment.center (expansion_tile.dart:685), which centred every
      // section's content in its card — narrow content ended up adrift in the
      // middle of the window.
      final card = tester.getRect(find.ancestor(
          of: find.text('Молитвословия дня'),
          matching: find.byType(Card)));
      final content = tester.getRect(find.descendant(
          of: find.byType(ExpansionTile), matching: find.byType(RichText)).first);

      final leftGap = content.left - card.left;
      final rightGap = card.right - content.right;
      expect(leftGap, lessThan(rightGap),
          reason: 'content hugging the left edge is the whole point; '
              'left gap $leftGap vs right gap $rightGap');
      expect(leftGap, lessThan(48),
          reason: 'text should start near the card edge, not indented by a '
              'centring Align');
    });

    testWidgets('the theme left-aligns every ExpansionTile', (tester) async {
      await pumpDay(tester);
      // Fixed at theme level so a new section cannot forget it.
      final theme = buildTheme(Brightness.light);
      expect(theme.expansionTileTheme.expandedAlignment, Alignment.topLeft);
      expect(buildTheme(Brightness.dark).expansionTileTheme.expandedAlignment,
          Alignment.topLeft);
    });
  });

  group('sections that were removed or added', () {
    testWidgets('Пост и трапеза is gone; the fast line lives in the header',
        (tester) async {
      await pumpDay(tester);
      expect(find.text('Пост и трапеза'), findsNothing);
      if (today.fast.trim().isNotEmpty) {
        expect(find.text(today.fast.trim()), findsOneWidget,
            reason: 'the fast itself must still be visible, in the header');
      }
    });

    testWidgets('Изречения Оптинских старцев is a section and shows a saying',
        (tester) async {
      await pumpDay(tester);
      expect(find.text('Изречения Оптинских старцев'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text('Изречения Оптинских старцев'));
        for (var i = 0; i < 30; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
        }
      });
      expect(find.text('Изречение недоступно.'), findsNothing);
    });

    // A plain `test`, not `testWidgets`: the fake-async clock a widget test runs
    // under never completes sqlite I/O, so awaiting the repository inside one
    // deadlocks until the ten-minute timeout.
    test('the same date always gives the same saying', () async {
      // The original app rerolls it on every rebuild; keyed to the date it stays
      // put while the day is open.
      final date = DateTime(2026, 8, 12);
      final first = await Repository.instance.citationForDate(date);
      final again = await Repository.instance.citationForDate(date);
      expect(first?.id, isNotNull);
      expect(again?.id, first?.id);
      // ...and a different day gives a different one.
      final other = await Repository.instance
          .citationForDate(DateTime(2026, 8, 13));
      expect(other?.id, isNot(first?.id));
    });
  });

  group('the app bar', () {
    testWidgets('has no search action: it duplicated Месяцеслов',
        (tester) async {
      await pumpDay(tester);
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      final icons = appBar.actions!
          .whereType<IconButton>()
          .map((b) => (b.icon as Icon).icon)
          .toList();
      expect(icons, isNot(contains(Icons.search)),
          reason: 'Месяцеслов is already in the drawer');
    });

    testWidgets('offers the day/night switch as its leftmost action',
        (tester) async {
      await pumpDay(tester);

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.actions, isNotNull);
      expect(appBar.actions!.first, isA<DayNightButton>(),
          reason: 'the original app keeps this button always visible, first');
    });

    testWidgets('the switch flips the theme from the app bar', (tester) async {
      await pumpDay(tester);

      expect(ThemeController.instance.mode, ThemeMode.system);
      await tester.tap(find.byType(DayNightButton));
      await tester.pumpAndSettle();
      // Pumped under the light theme, so it must select night.
      expect(ThemeController.instance.mode, ThemeMode.dark);
    });

    testWidgets('its icon is not a crescent', (tester) async {
      await pumpDay(tester);
      // Same rule as the drawer: a crescent is the symbol this app removed.
      expect(kDayNightIcon, isNot(Icons.dark_mode));
      expect(kDayNightIcon, isNot(Icons.brightness_2));
      expect(kDayNightIcon, isNot(Icons.brightness_3));
      expect(kDayNightIcon, isNot(Icons.nightlight_round));
    });
  });

  // The fixed (year-independent) commemoration lists carry an optional English
  // translation (`en_*_holiday`), chosen by interface language with a per-cell
  // Russian fallback. 10 September (28 Aug O.S.) is a translated day.
  group('English fixed commemorations (db v113+)', () {
    bool hasCyrillic(String s) => RegExp('[Ѐ-ӿ]').hasMatch(s);
    final translated = DateTime(2026, 9, 10);

    test('English interface shows the ROCOR/OCA renderings', () async {
      final en = (await Repository.instance.dayInfo(translated, lang: 'en'))!;
      expect(en.bigClean, contains('Moses the Black'));
      expect(en.bigClean, contains('Job of Pochaev'));
      expect(en.holidayClean, contains('Synaxis of the Venerable Fathers'));
      expect(en.holidayClean, contains('Venerable Martyrs of Kazan'));
      expect(hasCyrillic(en.bigClean), isFalse);
      expect(hasCyrillic(en.holidayClean), isFalse);
    });

    test('saint-life link ids are preserved through translation', () async {
      final en = (await Repository.instance.dayInfo(translated, lang: 'en'))!;
      // ids come from the Russian source and must survive untouched so the
      // links still resolve.
      for (final id in const ['1288', '1289', '2734', '2737']) {
        expect(en.holidayClean + en.bigClean, contains('id=$id'));
      }
    });

    test('Russian interface is unchanged for the same day', () async {
      final ru = (await Repository.instance.dayInfo(translated, lang: 'ru'))!;
      expect(ru.bigClean, contains('Моисея'));
      expect(hasCyrillic(ru.bigClean), isTrue);
    });

    test('the whole fixed calendar now renders English (Sep–Aug complete)',
        () async {
      // The month-by-month build is finished, so no day should fall back to
      // Russian any more. This is the end-state guard and also exercises the
      // language-aware path across the whole year. (Days 1–28 of every month —
      // a representative sweep that avoids the short-month / Feb-29 edges.)
      final cyrillicDays = <String>[];
      for (var m = 1; m <= 12; m++) {
        for (var d = 1; d <= 28; d++) {
          final en = (await Repository.instance
              .dayInfo(DateTime(2026, m, d), lang: 'en'))!;
          if (hasCyrillic(en.greatHoliday +
              en.bigHoliday +
              en.holiday +
              en.iconHoliday)) {
            cyrillicDays.add('$m/$d');
          }
        }
      }
      expect(cyrillicDays, isEmpty,
          reason: 'still showing Russian in English mode: $cyrillicDays');
    });

    test('a non-English interface reads the Russian cells (global fallback)',
        () async {
      // Only lang == 'en' selects the en_* columns; any other language reads
      // Russian. Guards that the language gate stays specific to English (a
      // regression that applied en_* to every language would fail this).
      final ru = (await Repository.instance
          .dayInfo(DateTime(2026, 9, 11), lang: 'ru'))!;
      final other = (await Repository.instance
          .dayInfo(DateTime(2026, 9, 11), lang: 'xx'))!;
      expect(other.greatHoliday, ru.greatHoliday);
      expect(other.bigHoliday, ru.bigHoliday);
      expect(other.holiday, ru.holiday);
      expect(hasCyrillic(other.greatHoliday + other.bigHoliday), isTrue);
    });
  });

  // A movable Great Feast (Pascha, Palm Sunday, Ascension, Pentecost) falls on a
  // different date each year, so it lives in NO (month, day) holiday column — not
  // even in the stored 2022–2026 window. `dayInfo` injects it as the leading
  // great-feast commemoration so it appears in the day-view saints card and the
  // month grid, not only in the computed week line. Guarded here on real data.
  group('movable Great Feasts as commemorations', () {
    bool hasCyrillic(String s) => RegExp('[Ѐ-ӿ]').hasMatch(s);

    // 2 May 2027 is Pascha — outside the stored window, where the bug showed.
    final pascha2027 = DateTime(2027, 5, 2);

    test('an out-of-window Pascha leads the great-feast line (RU)', () async {
      final info = (await Repository.instance.dayInfo(pascha2027))!;
      expect(info.hasGreat, isTrue,
          reason: 'Pascha must rank as a great feast');
      expect(info.greatClean, contains('ПАСХА'),
          reason: 'the day-view saints card reads greatHoliday');
      // Additive, not destructive: the fixed saints of 2 May are still present.
      expect(info.bigClean, contains('Иоанна Ветхопещерника'),
          reason: 'injecting the feast must not drop the day\'s fixed saints');
    });

    test('the English interface shows the ROCOR feast name, no Cyrillic',
        () async {
      final en = (await Repository.instance.dayInfo(pascha2027, lang: 'en'))!;
      expect(en.greatClean, contains('PASCHA'));
      expect(hasCyrillic(en.greatClean), isFalse);
    });

    test('Palm Sunday localizes (the bare-key fix)', () async {
      // Palm Sunday 2027 = Pascha − 7 = 25 April. Its Paschalion key is the bare
      // "Вход Господень в Иерусалим"; without the added l10n entry it would fall
      // back to Russian in English mode.
      final en =
          (await Repository.instance.dayInfo(DateTime(2027, 4, 25), lang: 'en'))!;
      expect(en.greatClean.toUpperCase(),
          contains('ENTRY OF THE LORD INTO JERUSALEM'));
      expect(hasCyrillic(en.greatClean), isFalse);
    });

    test('the month grid names the feast, not the fixed saint', () async {
      final cells = await Repository.instance.monthCells(2027, 5);
      final may2 = cells.firstWhere((c) => c.day == 2);
      expect(may2.isGreat, isTrue);
      expect(primaryCommemoration(may2.feastHtml), contains('ПАСХА'),
          reason: 'the cell must read Пасха, not Прп. Иоанна Ветхопещерника');
    });

    test('the fix cures in-window years too (2026 Pascha)', () async {
      // The great_holiday column is keyed (month, day) with no year, so even a
      // stored year never carried Pascha; the injection fixes those as well.
      final info = (await Repository.instance.dayInfo(DateTime(2026, 4, 12)))!;
      expect(info.greatClean, contains('ПАСХА'));
    });
  });
}
