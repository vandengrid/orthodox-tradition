// The reported bug: Church Slavonic prayer titles rendered in the default UI
// font (Roboto), which has no titla or combining accents, so "Мlтвы ќтрєнніz"
// came out mangled. The body already used a Slavonic face; the titles did not.
//
// This drives the real screen against the real database and asserts the font on
// the title styles flips to Ponomar only in Church Slavonic — a style assertion,
// so it needs no rasterisation and no font files loaded.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:orthodox_way/screens/detail_screen.dart';
import 'package:orthodox_way/screens/prayers_screen.dart';
import 'package:orthodox_way/settings_controller.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/widgets/html_view.dart';

import 'support/l10n.dart';
import 'support/test_database.dart';

/// Church Slavonic title Texts: a [Text] whose style names the Ponomar family.
final _ponomarTitles = find.byWidgetPredicate(
    (w) => w is Text && w.style?.fontFamily == 'Ponomar');

Future<void> _pumpPrayers(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1000, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(Brightness.light),
    localizationsDelegates: testL10nDelegates,
    supportedLocales: testSupportedLocales,
    locale: testLocale,
    home: const PrayersScreen(),
  ));
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await tester.pump();
  }
}

void main() {
  setUpAll(() async => TestDatabase.open());

  setUp(() => SettingsController.instance.resetForTest());

  testWidgets('prayer titles use Ponomar in Church Slavonic, not in Russian',
      (tester) async {
    await tester.runAsync(() async {
      await _pumpPrayers(tester);

      // Default is civil Russian: the group titles are laid out, and none of
      // them carries the Slavonic font.
      expect(find.byType(ExpansionTile), findsWidgets,
          reason: 'the Правила groups should be listed');
      expect(_ponomarTitles, findsNothing,
          reason: 'Russian titles must not use the Slavonic font');

      // Switch the language to Church Slavonic via the app-bar toggle.
      await tester.tap(find.byIcon(Icons.translate));
      await tester.pumpAndSettle();
      await tester.tap(find.text('RU - Церковно-славянский').last);
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }

      // Now the group titles render in Ponomar, so the titla and accents show.
      expect(_ponomarTitles, findsWidgets,
          reason: 'Church Slavonic titles must switch to the Ponomar font');
    });
  });

  group('HtmlView body font', () {
    // Guards the one line that sets the body face; a revert to the old family (or
    // to none) must fail here. No DB needed — a literal fragment renders.
    Future<TextStyle?> bodyStyle(WidgetTester tester,
        {required bool churchSlavonic}) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: HtmlView('<b>Мlтвы ќтрєнніz</b>',
              churchSlavonic: churchSlavonic),
        ),
      ));
      await tester.pump();
      return tester.widget<HtmlWidget>(find.byType(HtmlWidget)).textStyle;
    }

    testWidgets('is Ponomar when churchSlavonic', (tester) async {
      expect((await bodyStyle(tester, churchSlavonic: true))?.fontFamily,
          'Ponomar');
    });

    testWidgets('is not Ponomar otherwise', (tester) async {
      expect((await bodyStyle(tester, churchSlavonic: false))?.fontFamily,
          isNot('Ponomar'));
    });
  });

  group('DetailScreen app-bar title font', () {
    // The reader's title is the prayer name; in Church Slavonic it must use the
    // Slavonic face like the body, not the plain app-bar font.
    Future<String?> titleFontFamily(WidgetTester tester,
        {required bool churchSlavonic}) async {
      const title = 'Мл҃твы ᲂу҆́трєннїѧ';
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: testL10nDelegates,
        supportedLocales: testSupportedLocales,
        locale: testLocale,
        home: DetailScreen(
            title: title, html: '<b>тест</b>', churchSlavonic: churchSlavonic),
      ));
      await tester.pump();
      final titleText = tester.widget<Text>(find.descendant(
          of: find.byType(AppBar), matching: find.text(title)));
      return titleText.style?.fontFamily;
    }

    testWidgets('is Ponomar in Church Slavonic', (tester) async {
      expect(await titleFontFamily(tester, churchSlavonic: true), 'Ponomar');
    });

    testWidgets('is not Ponomar otherwise', (tester) async {
      expect(await titleFontFamily(tester, churchSlavonic: false),
          isNot('Ponomar'));
    });
  });

  testWidgets('the in-screen switch is transient — it never changes the default',
      (tester) async {
    await tester.runAsync(() async {
      await _pumpPrayers(tester);
      await tester.tap(find.byIcon(Icons.translate));
      await tester.pumpAndSettle();
      await tester.tap(find.text('RU - Церковно-славянский').last);
      await tester.pumpAndSettle();
    });
    // The persisted default the prayer book opens in is unchanged.
    expect(SettingsController.instance.prayersLanguage, 'ru');
  });
}
