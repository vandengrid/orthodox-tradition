// Does the night-theme colour remap actually reach the screen — and does it
// survive a *toggle*, not just a fresh open?
//
// `HtmlWidget` caches its built tree, so a remap applied only on first build
// would leave the prayer rubrics at #aa2c2c (2.77:1) for anyone who switched
// theme while reading — a failure that looks fixed on launch, which is worse
// than not fixing it. It turns out the package handles this already (`html` is
// one of its `rebuildTriggers`), so these are regression guards rather than
// coverage for a fix: they fail if a future change starts reusing the tree
// across brightnesses.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:orthodox_way/data/database.dart';
import 'package:orthodox_way/screens/detail_screen.dart';
import 'package:orthodox_way/theme.dart';

import 'support/l10n.dart';
import 'support/test_database.dart';

/// Every colour actually applied to rendered text.
Set<Color> _renderedTextColors(WidgetTester tester) {
  final colors = <Color>{};
  for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
    rich.text.visitChildren((span) {
      final color = span.style?.color;
      if (color != null) colors.add(color);
      return true;
    });
  }
  return colors;
}

/// Pumps the real event loop until the HTML parse has finished.
///
/// Above `kShouldBuildAsync` (10000 chars) the package parses in a spawned
/// isolate, so completion arrives on the real clock. Waiting for the loading
/// indicator to disappear beats a fixed pump count, which would silently assert
/// against a spinner.
Future<void> _letHtmlSettle(WidgetTester tester,
    {Duration timeout = const Duration(seconds: 30)}) async {
  final deadline = DateTime.now().add(timeout);
  var settledFrames = 0;
  while (DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 25));
    await tester.pump();
    final busy = find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
    // Counted inside the scroll view on purpose. Matching `RichText` anywhere
    // also matches the app bar title, which is present from the first frame —
    // so a whole-tree check returns before the content has re-rendered and the
    // assertions then read stale colours.
    final paragraphs = find
        .descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(RichText))
        .evaluate()
        .length;
    settledFrames = (!busy && paragraphs >= 1) ? settledFrames + 1 : 0;
    if (settledFrames >= 4) return;
  }
  fail('HTML content did not finish rendering within $timeout');
}

void main() {
  late String prayerHtml;

  setUpAll(() async {
    await TestDatabase.open();
    final rows = await AppDatabase.instance.db.query(
      'prayers_ru_pr',
      // Ordered: an unordered LIMIT is not guaranteed by SQL semantics, so a
      // database rebuild could silently repoint this at a different prayer and
      // fail as a confusing pixel diff.
      orderBy: 'sort',
      where: 'text_prayers LIKE ?',
      whereArgs: ['%aa2c2c%'],
      limit: 1,
    );
    prayerHtml = rows.first['text_prayers'] as String;
  });

  testWidgets('real prayer markup renders the baked red under the day theme',
      (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: testL10nDelegates,
        supportedLocales: testSupportedLocales,
        locale: testLocale,
        home: DetailScreen(title: 'Молитва', html: prayerHtml),
      ));
      await _letHtmlSettle(tester);
    });

    expect(_renderedTextColors(tester), contains(kLiturgicalRed),
        reason: 'the day theme must leave the authored colour alone');
  });

  testWidgets('night theme replaces it with the readable variant',
      (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        darkTheme: buildTheme(Brightness.dark),
        themeMode: ThemeMode.dark,
        theme: buildTheme(Brightness.light),
        localizationsDelegates: testL10nDelegates,
        supportedLocales: testSupportedLocales,
        locale: testLocale,
        home: DetailScreen(title: 'Молитва', html: prayerHtml),
      ));
      await _letHtmlSettle(tester);
    });

    final colors = _renderedTextColors(tester);
    expect(colors, contains(kLiturgicalRedDark));
    expect(colors, isNot(contains(kLiturgicalRed)),
        reason: 'the unreadable 2.77:1 red must not survive into night mode');
  });

  // The package has two build paths and they invalidate by different routes, so
  // both get a case.
  //
  // Under `kShouldBuildAsync` (10000 chars) HtmlWidget builds synchronously and
  // caches the tree; above it, the tree comes from a future created in initState.
  // `didUpdateWidget` invalidates on any change to `rebuildTriggers` — which
  // includes `html` — and that single branch clears the cache *and* recreates the
  // future, so both paths follow a changed string.
  testWidgets('a short prayer re-renders on a live theme flip (sync path)',
      (tester) async {
    const shortHtml =
        '<FONT COLOR=#aa2c2c> <i>Востав от сна, прежде всякого другого дела, '
        'стань благоговейно, произнеси:</i> </FONT><br>'
        '<b>Во имя Отца, и Сына, и Святаго Духа. Аминь.</b>';
    expect(shortHtml.length, lessThan(10000),
        reason: 'must stay on the synchronous, cached build path');

    final mode = ValueNotifier(ThemeMode.light);
    addTearDown(mode.dispose);

    // No runAsync needed on this path: no isolate is spawned.
    await tester.pumpWidget(ValueListenableBuilder<ThemeMode>(
      valueListenable: mode,
      builder: (context, value, _) => MaterialApp(
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: value,
        localizationsDelegates: testL10nDelegates,
        supportedLocales: testSupportedLocales,
        locale: testLocale,
        home: const DetailScreen(title: 'Молитва', html: shortHtml),
      ),
    ));
    await tester.pumpAndSettle();
    expect(_renderedTextColors(tester), contains(kLiturgicalRed));

    // The element tree is preserved, so this exercises didUpdateWidget rather
    // than a fresh State — which is the whole point.
    mode.value = ThemeMode.dark;
    await tester.pumpAndSettle();

    final flipped = _renderedTextColors(tester);
    expect(flipped, contains(kLiturgicalRedDark),
        reason: 'a cached tree would keep the unreadable red after a toggle');
    expect(flipped, isNot(contains(kLiturgicalRed)));
  });

  // Above 10000 chars the package parses in a spawned isolate via `compute()`.
  // That completes fine under `runAsync` (the tests above prove it) and only
  // stalls under FakeAsync, which is what `pumpAndSettle` uses.
  testWidgets('a long prayer is handed the remapped string on a live flip',
      (tester) async {
    expect(prayerHtml.length, greaterThan(10000),
        reason: 'must be on the isolate-backed build path');

    final mode = ValueNotifier(ThemeMode.light);
    addTearDown(mode.dispose);

    await tester.pumpWidget(ValueListenableBuilder<ThemeMode>(
      valueListenable: mode,
      builder: (context, value, _) => MaterialApp(
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: value,
        localizationsDelegates: testL10nDelegates,
        supportedLocales: testSupportedLocales,
        locale: testLocale,
        home: DetailScreen(title: 'Молитва', html: prayerHtml),
      ),
    ));
    await tester.pump();

    final before = tester.widget<HtmlWidget>(find.byType(HtmlWidget));
    expect(before.html.toLowerCase(), contains('aa2c2c'));

    mode.value = ThemeMode.dark;
    await tester.pump();
    // MaterialApp lerps the theme over 200ms via AnimatedTheme, and
    // `ThemeData.lerp` only switches `brightness` at the halfway point — so a
    // single pump still reports the old brightness.
    await tester.pump(const Duration(milliseconds: 400));

    final after = tester.widget<HtmlWidget>(find.byType(HtmlWidget));
    expect(after.html.toLowerCase(), isNot(contains('aa2c2c')));
    expect(after.html.toLowerCase(), contains('f3adab'));
    // Which is a different string, so the package must re-parse it.
    expect(after.html, isNot(before.html));
    expect(after.rebuildTriggers, isNot(before.rebuildTriggers));
  });

  // The end-to-end version on the isolate-backed path. `compute()` does complete
  // under `runAsync`; only `pumpAndSettle`'s FakeAsync clock stalls it.
  //
  // Polls the *colour set* rather than reusing `_letHtmlSettle`, whose condition
  // is already satisfied by the pre-flip tree — reusing it here would read stale
  // colours and pass regardless.
  testWidgets('a long prayer re-renders on a live theme flip (async path)',
      (tester) async {
    final mode = ValueNotifier(ThemeMode.light);
    addTearDown(mode.dispose);

    await tester.runAsync(() async {
      await tester.pumpWidget(ValueListenableBuilder<ThemeMode>(
        valueListenable: mode,
        builder: (context, value, _) => MaterialApp(
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: value,
          localizationsDelegates: testL10nDelegates,
        supportedLocales: testSupportedLocales,
        locale: testLocale,
        home: DetailScreen(title: 'Молитва', html: prayerHtml),
        ),
      ));
      await _letHtmlSettle(tester);
      expect(_renderedTextColors(tester), contains(kLiturgicalRed));

      mode.value = ThemeMode.dark;
      await tester.pump();
      // Clear the 200ms AnimatedTheme lerp: `ThemeData.lerp` only switches
      // brightness at the halfway point.
      await tester.pump(const Duration(milliseconds: 400));

      final deadline = DateTime.now().add(const Duration(seconds: 30));
      while (DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        await tester.pump();
        if (_renderedTextColors(tester).contains(kLiturgicalRedDark)) break;
      }
    });

    final flipped = _renderedTextColors(tester);
    expect(flipped, contains(kLiturgicalRedDark),
        reason: 'the re-parse after a toggle must reach the isolate path too');
    expect(flipped, isNot(contains(kLiturgicalRed)));
  });

  testWidgets('body text also follows the theme', (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: ThemeMode.dark,
        localizationsDelegates: testL10nDelegates,
        supportedLocales: testSupportedLocales,
        locale: testLocale,
        home: DetailScreen(title: 'Молитва', html: prayerHtml),
      ));
      await _letHtmlSettle(tester);
    });

    final onSurface = buildTheme(Brightness.dark).colorScheme.onSurface;
    expect(_renderedTextColors(tester), contains(onSurface));
  });
}
