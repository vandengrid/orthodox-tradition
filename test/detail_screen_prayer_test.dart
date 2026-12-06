// The prayer reader's two extra controls (DetailScreen in "prayer mode"):
//  - an info button showing the text's source + licence, and
//  - a language button that transiently switches THIS prayer's language.
// Driven against the real database.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/database.dart';
import 'package:orthodox_way/screens/detail_screen.dart';
import 'package:orthodox_way/settings_controller.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/widgets/day_night_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/l10n.dart';
import 'support/test_database.dart';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 15; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await t.pump();
  }
}

Map<String, Object?> _rawOf(Map<String, Object?> row) => {
      'is_en': true,
      'src_name': row['src_name'],
      'src_url': row['src_url'],
      'src_license': row['src_license'],
      'src_license_url': row['src_license_url'],
      'src_note': row['src_note'],
    };

void main() {
  late String creedUid; // the Creed exists in ru, cs and en
  late String enText;
  late Map<String, Object?> enRaw;
  late String matinsUid; // an edited prayer: carries an editorial note
  late String matinsText;
  late Map<String, Object?> matinsRaw;

  setUpAll(() async {
    await TestDatabase.open();
    final ru = (await AppDatabase.instance.db.query('prayers_ru_pr',
            columns: ['uid'],
            where: 'name_prayers = ?',
            whereArgs: ['Символ веры'],
            limit: 1))
        .single;
    creedUid = ru['uid'] as String;
    final en = (await AppDatabase.instance.db.query('prayers_en_pr',
            where: 'uid = ?', whereArgs: [creedUid], limit: 1))
        .single;
    enText = en['text_prayers'] as String;
    enRaw = _rawOf(en);

    final matins = (await AppDatabase.instance.db.query('prayers_en_pr',
            where: 'name_prayers = ?', whereArgs: ['Matins'], limit: 1))
        .single;
    matinsUid = matins['uid'] as String;
    matinsText = matins['text_prayers'] as String;
    matinsRaw = _rawOf(matins);
  });

  Future<void> pumpCreed(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      localizationsDelegates: testL10nDelegates,
      supportedLocales: testSupportedLocales,
      locale: testLocale,
      home: DetailScreen(
        title: 'The Symbol of Faith',
        html: enText,
        prayerUid: creedUid,
        prayerKind: 'pr',
        prayerLang: 'en',
        prayerRaw: enRaw,
      ),
    ));
    await _settle(tester); // let initState's prayerLanguages() query resolve
  }

  testWidgets('prayer mode shows the info and language buttons', (tester) async {
    await tester.runAsync(() async {
      await pumpCreed(tester);
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
      // The Creed exists in ru/cs/en, so the language switch is offered.
      expect(find.byIcon(Icons.translate), findsOneWidget);
    });
  });

  testWidgets('the reader has a day/night toggle and a settings sheet that '
      'resets the font', (tester) async {
    SharedPreferences.setMockInitialValues({});
    SettingsController.instance.resetForTest();
    await tester.runAsync(() async {
      await pumpCreed(tester);

      // The A−/A+ buttons are gone; in their place a day/night toggle and the
      // reading-settings sheet trigger.
      expect(find.byIcon(Icons.text_decrease), findsNothing);
      expect(find.byIcon(kDayNightIcon), findsOneWidget);
      expect(find.byIcon(Icons.tune), findsOneWidget);

      // A non-default font, then open the sheet and reset it back.
      await SettingsController.instance.setReaderFontScale(1.4);
      await tester.tap(find.byIcon(Icons.tune));
      await _settle(tester);
      expect(find.text('Настройки чтения'), findsOneWidget);
      expect(find.text('140%'), findsOneWidget);
      // The screen-timeout override lives only on the Settings screen — it must
      // not leak into the in-reader sheet.
      expect(find.text('Не гасить экран'), findsNothing);

      tester
          .widget<TextButton>(
              find.widgetWithText(TextButton, 'Сбросить настройки'))
          .onPressed!();
      await _settle(tester);
      expect(SettingsController.instance.readerFontScale,
          SettingsController.readerFontScaleDefault);
    });
  });

  testWidgets('a plain reader (no prayer context) has neither button',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      localizationsDelegates: testL10nDelegates,
      supportedLocales: testSupportedLocales,
      locale: testLocale,
      home: const DetailScreen(title: 'Житие', html: '<b>текст</b>'),
    ));
    await tester.pump();
    expect(find.byIcon(Icons.info_outline), findsNothing);
    expect(find.byIcon(Icons.translate), findsNothing);
  });

  testWidgets('info shows the source and licence; Hapgood for English',
      (tester) async {
    await tester.runAsync(() async {
      await pumpCreed(tester);
      await tester.tap(find.byIcon(Icons.info_outline));
      await _settle(tester);
      final dialog = find.byType(AlertDialog);
      expect(find.descendant(of: dialog, matching: find.textContaining('Hapgood')),
          findsOneWidget);
      expect(
          find.descendant(
              of: dialog, matching: find.textContaining('Public domain')),
          findsOneWidget);
      // The Creed is reproduced verbatim, so it carries no editorial note.
      expect(
          find.descendant(
              of: dialog, matching: find.textContaining('modern-neutral')),
          findsNothing);
    });
  });

  testWidgets('an edited prayer shows its editorial note in the info panel',
      (tester) async {
    await tester.runAsync(() async {
      tester.view.physicalSize = const Size(1000, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: testL10nDelegates,
        supportedLocales: testSupportedLocales,
        locale: testLocale,
        home: DetailScreen(
          title: 'Matins',
          html: matinsText,
          prayerUid: matinsUid,
          prayerKind: 'pr',
          prayerLang: 'en',
          prayerRaw: matinsRaw,
        ),
      ));
      await _settle(tester);
      await tester.tap(find.byIcon(Icons.info_outline));
      await _settle(tester);
      final dialog = find.byType(AlertDialog);
      // The note explains the modern-neutral change (body text, locale-neutral).
      expect(
          find.descendant(
              of: dialog, matching: find.textContaining('modern-neutral')),
          findsOneWidget);
      expect(
          find.descendant(
              of: dialog, matching: find.textContaining("all other text is Orloff's")),
          findsOneWidget);
    });
  });

  testWidgets('switching language is transient: title and source follow',
      (tester) async {
    await tester.runAsync(() async {
      await pumpCreed(tester);
      expect(find.text('The Symbol of Faith'), findsOneWidget);

      // Switch to Russian (civil) via the language menu.
      await tester.tap(find.byIcon(Icons.translate));
      await tester.pumpAndSettle();
      await tester.tap(find.text('RU - Гражданский').last);
      await _settle(tester); // fetch + menu close

      // The title (and body) are now Russian.
      expect(find.text('Символ веры'), findsOneWidget);
      expect(find.text('The Symbol of Faith'), findsNothing);

      // The info now credits the upstream app (Apache-2.0), not Hapgood.
      await tester.tap(find.byIcon(Icons.info_outline));
      await _settle(tester);
      final dialog = find.byType(AlertDialog);
      expect(
          find.descendant(of: dialog, matching: find.textContaining('Apache')),
          findsOneWidget);
      expect(
          find.descendant(of: dialog, matching: find.textContaining('Hapgood')),
          findsNothing);
    });
  });
}
