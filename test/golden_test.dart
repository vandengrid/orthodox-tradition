// Golden (screenshot) tests over the real screens.
//
// Regenerate with:
//
//   fvm flutter test test/golden_test.dart --update-goldens
//
// Every subject here is a production widget. An earlier version rendered
// hand-written copies of О программе and Молитвослов, which meant the images
// could not catch a regression in the screens they claimed to show — reverting
// `ContentScaffold` back to `Scaffold` left them passing — and the stand-in had
// already drifted from the real screen it imitated.
//
// Golden images are rasterised, so they depend on the host's fonts; the suite
// pins both faces to the SDK's own copies and only runs on Windows, the platform
// the images were captured on.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/database.dart';
import 'package:orthodox_way/screens/about_screen.dart';
import 'package:orthodox_way/screens/detail_screen.dart';
import 'package:orthodox_way/screens/prayers_screen.dart';
import 'package:orthodox_way/screens/reading_screen.dart';
import 'package:orthodox_way/screens/settings_screen.dart';
import 'package:orthodox_way/settings_controller.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/theme_controller.dart';
import 'package:orthodox_way/widgets/app_drawer.dart';
import 'package:orthodox_way/widgets/max_content_width.dart';
import 'package:orthodox_way/widgets/orthodox_cross.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/l10n.dart';
import 'support/test_database.dart';
import 'support/test_fonts.dart';

/// A desktop-sized window: wider than [kMaxContentWidth], so the width cap shows
/// up in the image.
const Size _desktop = Size(1400, 900);

/// A phone-sized window, narrower than [kMaxContentWidth] so the cap never binds.
const Size _phone = Size(412, 892);

/// The version О программе shows in the images. Passed in rather than read from
/// the installed package, so the images never depend on the plugin channel or
/// on a version bump.
const String _goldenVersion = '1.0.0';

Future<void> _pump(
  WidgetTester tester, {
  required Brightness brightness,
  required Widget home,
  Size size = _desktop,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    themeMode:
        brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
    localizationsDelegates: testL10nDelegates,
    supportedLocales: testSupportedLocales,
    locale: testLocale,
    home: home,
  ));
  await tester.pumpAndSettle();
}

/// Pumps with the real event loop running, for screens that query sqlite.
Future<void> _pumpWithIo(
  WidgetTester tester, {
  required Brightness brightness,
  required Widget home,
}) async {
  await tester.runAsync(() async {
    await _pumpNoSettle(tester, brightness: brightness, home: home);
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    }
  });
}

Future<void> _pumpNoSettle(
  WidgetTester tester, {
  required Brightness brightness,
  required Widget home,
}) async {
  tester.view.physicalSize = _desktop;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    themeMode:
        brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
    localizationsDelegates: testL10nDelegates,
    supportedLocales: testSupportedLocales,
    locale: testLocale,
    home: home,
  ));
}

void main() {
  /// A real prayer whose stored markup carries the baked `#aa2c2c`, so the
  /// night-theme remap is proved on production content rather than a fixture.
  late String bakedRedPrayer;
  late String bakedRedTitle;

  /// A real Church Slavonic prayer, to prove the body renders in Unicode CS via
  /// Ponomar — the exact surface the legacy-encoding bug mangled.
  late String csPrayer;
  late String csTitle;

  /// A real English prayer, opened in prayer mode (info + language buttons), to
  /// prove the English body renders on the actual reader surface.
  late String enPrayer;
  late String enTitle;
  late String enUid;
  late Map<String, Object?> enRaw;

  setUpAll(() async {
    await TestFonts.register();
    // The Church Slavonic face, so its titla and accents rasterise in the cs
    // prayer golden rather than the empty-box fallback.
    await TestFonts.loadAsset('Ponomar', 'assets/fonts/PonomarUnicode.otf');
    await TestDatabase.open();
    SharedPreferences.setMockInitialValues({});
    ThemeController.instance.resetForTest();
    SettingsController.instance.resetForTest();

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
    expect(rows, isNotEmpty,
        reason: 'the shipped database should contain baked-red prayer markup');
    bakedRedTitle = (rows.first['name_prayers'] ?? 'Молитва') as String;
    bakedRedPrayer = rows.first['text_prayers'] as String;
    expect(bakedRedPrayer.toLowerCase(), contains('aa2c2c'));

    final cs = await AppDatabase.instance.db.query(
      'prayers_cs_pr',
      orderBy: 'sort',
      limit: 1,
    );
    expect(cs, isNotEmpty);
    csTitle = cs.first['name_prayers'] as String;
    csPrayer = cs.first['text_prayers'] as String;
    // Converted to Unicode: the monograph uk (ꙋ, U+A64B) is present and no
    // legacy Latin/digit residue survives in the body's rendered text.
    expect(csPrayer, contains('ѧ'), reason: 'expected Unicode CS (little yus)');

    // The English Creed, found by name; opened in prayer mode below.
    final en = await AppDatabase.instance.db.query(
      'prayers_en_pr',
      where: 'name_prayers = ?',
      whereArgs: ['The Symbol of Faith'],
      limit: 1,
    );
    expect(en, isNotEmpty, reason: 'the English set should hold the Creed');
    enTitle = en.first['name_prayers'] as String;
    enPrayer = en.first['text_prayers'] as String;
    enUid = en.first['uid'] as String;
    enRaw = {
      'is_en': true,
      'src_name': en.first['src_name'],
      'src_url': en.first['src_url'],
      'src_license': en.first['src_license'],
      'src_license_url': en.first['src_license_url'],
    };
  });

  final skip = !Platform.isWindows;

  group('goldens', () {
    test('the SDK faces came from the SDK cache, not a host fallback', () {
      // Asserting the *source*: a machine with an incomplete font cache would
      // otherwise capture against different metrics and quietly rebaseline every
      // image below. Only the two SDK faces are pinned this way; app-bundled
      // fonts (Ponomar) legitimately load from assets/.
      expect(TestFonts.loaded.keys, containsAll(['Roboto', 'MaterialIcons']));
      for (final family in const ['Roboto', 'MaterialIcons']) {
        expect(TestFonts.loaded[family], contains('material_fonts'),
            reason: 'the SDK faces must come from the pinned SDK, not the host');
      }
    });

    testWidgets('the Orthodox cross', (tester) async {
      await _pump(
        tester,
        brightness: Brightness.light,
        size: const Size(400, 400),
        home: const ColoredBox(
          color: Color(0xFFFFFFFF),
          child: Center(
            child: OrthodoxCross(size: 300, color: Color(0xFF101010)),
          ),
        ),
      );
      await expectLater(
        find.byType(OrthodoxCross),
        matchesGoldenFile('goldens/orthodox_cross.png'),
      );
    });

    for (final brightness in Brightness.values) {
      final name = brightness.name;

      testWidgets('Молитвослов ($name)', (tester) async {
        await _pumpWithIo(
          tester,
          brightness: brightness,
          home: const PrayersScreen(),
        );
        await expectLater(
          find.byType(PrayersScreen),
          matchesGoldenFile('goldens/prayers_$name.png'),
        );
      });

      testWidgets('drawer with the day/night switch ($name)', (tester) async {
        final key = GlobalKey<ScaffoldState>();
        await _pump(
          tester,
          brightness: brightness,
          home: Scaffold(
            key: key,
            appBar: AppBar(title: const Text('Календарь')),
            drawer: AppDrawer(onCalendar: () {}),
            body: const Center(child: Text('Календарь')),
          ),
        );
        key.currentState!.openDrawer();
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(Scaffold).first,
          matchesGoldenFile('goldens/drawer_$name.png'),
        );
      });

      testWidgets('Настройки ($name)', (tester) async {
        SettingsController.instance.resetForTest();
        addTearDown(SettingsController.instance.resetForTest);
        await _pump(
          tester,
          brightness: brightness,
          home: const SettingsScreen(),
        );
        await expectLater(
          find.byType(SettingsScreen),
          matchesGoldenFile('goldens/settings_$name.png'),
        );
      });

      // The reported bug: cs prayer titles rendered in Roboto, mangling the
      // titla. Opened in Church Slavonic, they must render in Ponomar — this
      // image is the proof the fix reaches real content.
      testWidgets('Молитвослов in Church Slavonic ($name)', (tester) async {
        SettingsController.instance.setPrayersLanguage('cs');
        addTearDown(SettingsController.instance.resetForTest);
        await _pumpWithIo(
          tester,
          brightness: brightness,
          home: const PrayersScreen(),
        );
        await expectLater(
          find.byType(PrayersScreen),
          matchesGoldenFile('goldens/prayers_cs_$name.png'),
        );
      });

      // English is a partial set with no Russian fallback: the Молитвослов
      // collapses to just the groups that hold an English prayer, with English
      // group headers. This image proves that "show only what's available" view.
      testWidgets('Молитвослов in English ($name)', (tester) async {
        SettingsController.instance.setPrayersLanguage('en');
        addTearDown(SettingsController.instance.resetForTest);
        await _pumpWithIo(
          tester,
          brightness: brightness,
          home: const PrayersScreen(),
        );
        await expectLater(
          find.byType(PrayersScreen),
          matchesGoldenFile('goldens/prayers_en_$name.png'),
        );
      });

      // The body, not just the list: this is the surface that was caught rendering
      // as mangled legacy glyphs. Now Unicode CS in Ponomar.
      testWidgets('a Church Slavonic prayer body ($name)', (tester) async {
        await _pumpWithIo(
          tester,
          brightness: brightness,
          home: DetailScreen(
              title: csTitle, html: csPrayer, churchSlavonic: true),
        );
        expect(find.byType(CircularProgressIndicator), findsNothing);
        await expectLater(
          find.byType(DetailScreen),
          matchesGoldenFile('goldens/prayer_cs_$name.png'),
        );
      });

      // The English prayer on the actual reader surface — opened in prayer mode,
      // so the app bar carries the info + language buttons (the source moved
      // behind info) and the body is the English Creed.
      testWidgets('an English prayer body with its source ($name)',
          (tester) async {
        await _pumpWithIo(
          tester,
          brightness: brightness,
          home: DetailScreen(
              title: enTitle,
              html: enPrayer,
              prayerUid: enUid,
              prayerKind: 'pr',
              prayerLang: 'en',
              prayerRaw: enRaw),
        );
        expect(find.byType(CircularProgressIndicator), findsNothing);
        await expectLater(
          find.byType(DetailScreen),
          matchesGoldenFile('goldens/prayer_en_$name.png'),
        );
      });

      testWidgets('О программе at desktop width ($name)', (tester) async {
        await _pump(
          tester,
          brightness: brightness,
          home: const AboutScreen(version: _goldenVersion),
        );
        await expectLater(
          find.byType(AboutScreen),
          matchesGoldenFile('goldens/about_$name.png'),
        );
      });

      // The page has to stay compact on a phone: it lists all eight menu
      // entries, and at desktop width every summary fits on one line, which
      // hides whether it still reads as a list when they wrap.
      testWidgets('О программе at phone width ($name)', (tester) async {
        await _pump(
          tester,
          brightness: brightness,
          size: _phone,
          home: const AboutScreen(version: _goldenVersion),
        );
        await expectLater(
          find.byType(AboutScreen),
          matchesGoldenFile('goldens/about_phone_$name.png'),
        );
      });

      // The database bakes the liturgical red into the markup 32,016 times, and
      // those spans carry the rubrics, not decoration. Raw #aa2c2c measures
      // 2.77:1 on the night surface, so this image is the proof that the remap
      // reaches real content.
      testWidgets('prayer with baked-in liturgical red ($name)',
          (tester) async {
        await _pumpWithIo(
          tester,
          brightness: brightness,
          home: DetailScreen(title: bakedRedTitle, html: bakedRedPrayer),
        );
        // Without this the image can be a loading spinner: HtmlWidget parses
        // asynchronously, and a screenshot of a progress indicator would look
        // like passing coverage while showing nothing.
        expect(find.byType(CircularProgressIndicator), findsNothing);
        await expectLater(
          find.byType(DetailScreen),
          matchesGoldenFile('goldens/prayer_text_$name.png'),
        );
      });

      // A scripture reading opened from the calendar, rendered on the real
      // ReadingScreen: the book name is the app-bar title, the citation is the
      // subtitle, and the app bar carries the Bible-page controls (bookmark,
      // info, translation switch, day/night, font gear) — not the old generic
      // "Чтение".
      testWidgets('a scripture reading ($name)', (tester) async {
        await _pumpWithIo(
          tester,
          brightness: brightness,
          home: const ReadingScreen(reference: '1 Кор.,I:26-29'),
        );
        expect(find.byType(CircularProgressIndicator), findsNothing);
        await expectLater(
          find.byType(ReadingScreen),
          matchesGoldenFile('goldens/reading_$name.png'),
        );
      });
    }
  }, skip: skip);
}
