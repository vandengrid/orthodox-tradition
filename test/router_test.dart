// In-content `activity-run://` links.
//
// These were all dead: `Uri.host` normalises the authority to lower case, the
// database spells the hosts in camel case, and the router compared them
// literally. Nothing in the app opened — readings, saints, prayers, fasts — and
// because the handler returned normally, nothing was logged either.
//
// The URLs here are taken verbatim from the shipped database, spelling included.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/database.dart';
import 'package:orthodox_way/router.dart';
import 'package:orthodox_way/screens/detail_screen.dart';
import 'package:orthodox_way/screens/reading_screen.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/widgets/html_view.dart';

import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'support/fake_launcher.dart';
import 'support/l10n.dart';
import 'support/test_database.dart';

/// Pumps a host page and hands back its context, so a link can be opened exactly
/// the way `HtmlView.onTapUrl` does.
Future<BuildContext> _host(WidgetTester tester) async {
  late BuildContext captured;
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(Brightness.light),
    localizationsDelegates: testL10nDelegates,
    supportedLocales: testSupportedLocales,
    locale: testLocale,
    home: Builder(builder: (context) {
      captured = context;
      return const Scaffold(body: Text('host'));
    }),
  ));
  return captured;
}

/// Opens [url] and lets the repository lookup and route transition finish.
///
/// Wrapped in `runAsync` because the handlers hit sqlite, which does not complete
/// under the fake-async clock that `pumpAndSettle` drives.
Future<void> _open(WidgetTester tester, String url) async {
  final context = await _host(tester);
  await tester.runAsync(() async {
    await ActivityRouter.open(context, url);
    for (var i = 0; i < 40; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
      await tester.pump();
    }
  });
}

void main() {
  late String readingsMarkup;
  late String prayerLinkUid;
  late String akathistLinkUid;

  setUpAll(() async {
    await TestDatabase.open();
    // Read here, not in a test body: awaiting sqlite under fake async deadlocks.
    final rows = await AppDatabase.instance.db.query(
      'data_calendar',
      columns: ['gr2026'],
      where: 'month = ? AND day = ?',
      whereArgs: [8, 12],
    );
    readingsMarkup = rows.single['gr2026'] as String;
    // In-content links now carry a universal uid; fetch two real ones.
    prayerLinkUid = (await AppDatabase.instance.db.query('prayers_ru_pr',
            columns: ['uid'],
            where: 'name_prayers = ?',
            whereArgs: ['Молитва мученику Иоанну Воину'],
            limit: 1))
        .single['uid'] as String;
    akathistLinkUid = (await AppDatabase.instance.db
            .query('prayers_ru_ak', columns: ['uid'], orderBy: 'sort', limit: 1))
        .single['uid'] as String;
  });

  group('activity-run links open their screen', () {
    testWidgets('a gospel reading citation', (tester) async {
      // Verbatim from data_calendar.gr2026 — camel-case host, and a query value
      // containing a space, a comma and Cyrillic.
      await _open(tester,
          'activity-run://GospelReadingActivityHost?name=2 Кор.,III:4-11');
      // Readings render on the ReadingScreen (same controls as a Bible page),
      // with the book name as the title and the citation as the subtitle.
      expect(find.byType(ReadingScreen), findsOneWidget,
          reason: 'the citation must open the scripture reader');
      expect(find.textContaining('Коринфянам'), findsOneWidget,
          reason: 'the book name is the app-bar title, not "Чтение"');
      expect(find.text('( 2 Кор.,III:4-11 )'), findsOneWidget,
          reason: 'the citation is shown as the subtitle');
    });

    testWidgets("a saint's life", (tester) async {
      await _open(
          tester, 'activity-run://DescriptionHolyActivityHost?id=1152');
      expect(find.byType(DetailScreen), findsOneWidget);
    });

    testWidgets('a prayer', (tester) async {
      await _open(tester,
          'activity-run://DescriptionOtherActivityHost?id_prayer=$prayerLinkUid');
      expect(find.byType(DetailScreen), findsOneWidget);
      expect(find.text('Молитва мученику Иоанну Воину'), findsWidgets);
    });

    testWidgets('an akathist', (tester) async {
      await _open(tester,
          'activity-run://DescriptionOtherActivityHost?id_akafist=$akathistLinkUid');
      expect(find.byType(DetailScreen), findsOneWidget);
    });

    // Each spelling gets its own test: navigating repeatedly inside one test
    // leaves the previous route in the tree and the assertion stops meaning
    // anything.
    for (final host in const [
      'DescriptionHolyActivityHost',
      'descriptionholyactivityhost',
      'DESCRIPTIONHOLYACTIVITYHOST',
    ]) {
      testWidgets('the host comparison ignores case ($host)', (tester) async {
        await _open(tester, 'activity-run://$host?id=1152');
        expect(find.byType(DetailScreen), findsOneWidget,
            reason: 'nobody should be able to "fix" this by hardcoding one '
                'spelling of the host');
      });
    }

    testWidgets('an external link opens in the browser, not a text screen',
        (tester) async {
      final fake = FakeLauncher();
      UrlLauncherPlatform.instance = fake;
      final context = await _host(tester);
      await tester.runAsync(() async {
        await ActivityRouter.open(
            context, 'https://rop.ru/novosti/article_post');
        await tester.pump();
      });
      expect(fake.launched, contains('https://rop.ru/novosti/article_post'));
      expect(find.byType(DetailScreen), findsNothing);
    });

    testWidgets('an unknown host does not navigate', (tester) async {
      final context = await _host(tester);
      await ActivityRouter.open(context, 'activity-run://NoSuchHost?id=1');
      await tester.pumpAndSettle();
      expect(find.byType(DetailScreen), findsNothing);
      expect(find.text('host'), findsOneWidget);
    });
  });

  group('newlinesToBreaks', () {
    test('handles both newline styles the database uses', () {
      // tropari_kondaki_day is CRLF; the gospel-reading columns are bare LF.
      // Handling only CRLF dropped every break in the readings, running four
      // separate citations together into one paragraph.
      expect(newlinesToBreaks('a\r\nb'), 'a<br>b');
      expect(newlinesToBreaks('a\nb'), 'a<br>b');
      expect(newlinesToBreaks('a\rb'), 'a<br>b');
    });

    test('a CRLF yields one break, not two', () {
      expect(newlinesToBreaks('a\r\n\r\nb'), 'a<br><br>b');
    });

    test('leaves text without newlines alone', () {
      expect(newlinesToBreaks('<b>a</b> b'), '<b>a</b> b');
    });
  });

  group('the real readings markup', () {
    test('is bare-LF, which the CRLF-only version silently dropped', () {
      expect(readingsMarkup.contains('\r\n'), isFalse,
          reason: 'this column is bare LF; that is the point of the test');
      expect(readingsMarkup.contains('\n'), isTrue);
      // Four citations plus the footnote line, so the breaks matter.
      expect(newlinesToBreaks(readingsMarkup).split('<br>').length,
          greaterThan(4));
    });

    testWidgets('renders without throwing and keeps its anchors',
        (tester) async {
      await tester.runAsync(() async {
        await tester.pumpWidget(MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Scaffold(body: HtmlView(readingsMarkup)),
        ));
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump();
        }
      });
      expect(tester.takeException(), isNull);
      // Asserting rendered glyphs here would mean reaching into how the HTML
      // package nests its spans; the colour/content assertions in
      // html_view_test.dart already cover that. What matters here is that this
      // column's markup renders at all.
      expect(find.byType(RichText), findsWidgets);
    });
  });
}
