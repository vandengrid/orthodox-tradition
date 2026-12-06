import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/screens/settings_screen.dart';
import 'package:orthodox_way/settings_controller.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/l10n.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(900, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    localizationsDelegates: testL10nDelegates,
    supportedLocales: testSupportedLocales,
    locale: testLocale,
    home: const SettingsScreen(),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    ThemeController.instance.resetForTest();
    SettingsController.instance.resetForTest();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows the appearance and language sections with all rows',
      (tester) async {
    await _pump(tester);
    expect(find.text('ОФОРМЛЕНИЕ'), findsOneWidget);
    expect(find.text('ЯЗЫК'), findsOneWidget);
    expect(find.text('Режим День/Ночь'), findsOneWidget);
    expect(find.text('Язык интерфейса'), findsOneWidget);
    expect(find.text('Язык молитв'), findsOneWidget);
    expect(find.text('Язык Библии'), findsOneWidget);
    // The default values are shown as subtitles. Prayers and Bible carry a
    // language-tag marker ("RU - …"); interface language does not (it is the
    // language itself).
    expect(find.text('Системный'), findsOneWidget);
    expect(find.text('RU - Синодальный перевод'), findsOneWidget);
  });

  testWidgets('choosing an interface language updates it and preselects the '
      'matching prayers + Bible languages', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Язык интерфейса'));
    await tester.pumpAndSettle();

    // The picker offers both endonyms plus the system option.
    expect(find.widgetWithText(RadioListTile<String>, 'Русский'),
        findsOneWidget);
    await tester.tap(find.widgetWithText(RadioListTile<String>, 'English'));
    await tester.pumpAndSettle();

    final s = SettingsController.instance;
    expect(s.interfaceLanguage, 'en');
    // Endonym shows regardless of the (still-Russian) UI locale.
    expect(find.text('English'), findsOneWidget);
    // The content languages followed the interface to English, through the real
    // UI path, and the tiles show it.
    expect(s.prayersLanguage, 'jv');
    expect(s.bibleTranslation, 'brenton_kjv');
    expect(find.textContaining('Brenton Septuagint / KJV'), findsOneWidget);
  });

  testWidgets('the prayers language default can be switched to Church Slavonic',
      (tester) async {
    await _pump(tester);
    expect(find.text('RU - Гражданский'), findsOneWidget);

    await tester.tap(find.text('Язык молитв'));
    await tester.pumpAndSettle();
    await tester.tap(
        find.widgetWithText(RadioListTile<String>, 'RU - Церковно-славянский'));
    await tester.pumpAndSettle();

    expect(SettingsController.instance.prayersLanguage, 'cs');
    expect(find.text('RU - Церковно-славянский'), findsOneWidget);
  });

  testWidgets('the reading section adjusts the font/spacing and resets',
      (tester) async {
    await _pump(tester);
    final s = SettingsController.instance;

    expect(find.text('ЧТЕНИЕ'), findsOneWidget);
    expect(find.text('Размер шрифта'), findsOneWidget);
    expect(find.text('Межстрочный интервал'), findsOneWidget);
    // At the defaults the value labels read 100% / 1.4 and reset is disabled.
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('1.4'), findsOneWidget);
    final resetBefore =
        tester.widget<TextButton>(find.widgetWithText(TextButton, 'Сбросить настройки'));
    expect(resetBefore.onPressed, isNull);

    // A change made elsewhere is reflected live, and now reset has work to do.
    await s.setReaderFontScale(1.3);
    await tester.pump();
    expect(find.text('130%'), findsOneWidget);
    final resetAfter =
        tester.widget<TextButton>(find.widgetWithText(TextButton, 'Сбросить настройки'));
    expect(resetAfter.onPressed, isNotNull);

    // Reset restores both defaults.
    await tester.tap(find.widgetWithText(TextButton, 'Сбросить настройки'));
    await tester.pumpAndSettle();
    expect(s.readerFontScale, SettingsController.readerFontScaleDefault);
    expect(s.readerLineHeight, SettingsController.readerLineHeightDefault);
    expect(find.text('100%'), findsOneWidget);
  });

  testWidgets('the screen section overrides the dim timeout via a slider',
      (tester) async {
    await _pump(tester);
    final s = SettingsController.instance;

    expect(find.text('ЭКРАН'), findsOneWidget);
    expect(find.text('Не гасить экран'), findsOneWidget);
    // At the default (0) the value reads "Система" (follow the system).
    expect(find.text('Система'), findsOneWidget);

    // A change made elsewhere is reflected live as "N мин".
    await s.setScreenTimeoutMinutes(5);
    await tester.pump();
    expect(find.text('5 мин'), findsOneWidget);
    expect(find.text('Система'), findsNothing);
  });

  testWidgets('the duplicated day/night control offers Day, Night and System',
      (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Режим День/Ночь'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(RadioListTile<ThemeMode>, 'День'), findsOneWidget);
    expect(find.widgetWithText(RadioListTile<ThemeMode>, 'Как в системе'),
        findsOneWidget);
    await tester.tap(find.widgetWithText(RadioListTile<ThemeMode>, 'Ночь'));
    await tester.pumpAndSettle();

    expect(ThemeController.instance.mode, ThemeMode.dark);
  });

  group('interface language preselects the content languages', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SettingsController.instance.resetForTest();
    });
    final s = SettingsController.instance;

    test('English interface -> Jordanville prayers + Brenton/KJV Bible', () async {
      await s.setInterfaceLanguage('en');
      expect(s.prayersLanguage, 'jv');
      expect(s.bibleTranslation, 'brenton_kjv');
    });

    test('Russian interface -> civil (Гражданский) prayers + Synodal Bible',
        () async {
      await s.setInterfaceLanguage('en'); // move away from the ru default first
      await s.setInterfaceLanguage('ru');
      expect(s.prayersLanguage, 'ru'); // civil, not Church Slavonic
      expect(s.bibleTranslation, 'synodal');
    });

    test('re-selecting the same interface does not clobber a manual override',
        () async {
      await s.setInterfaceLanguage('ru'); // syncs ru/synodal
      await s.setBibleTranslation('web'); // deliberate override
      await s.setPrayersLanguage('cs');
      await s.setInterfaceLanguage('ru'); // a no-op set must not resync
      expect(s.bibleTranslation, 'web');
      expect(s.prayersLanguage, 'cs');
    });
  });
}
