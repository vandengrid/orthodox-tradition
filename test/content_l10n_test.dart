// The content-translation layer: Russian is the source and the global fallback,
// and the feast / remembrance screens must be fully English in English mode.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/l10n/app_localizations.dart';
import 'package:orthodox_way/l10n/content_l10n.dart';
import 'package:orthodox_way/screens/holidays_screen.dart';
import 'package:orthodox_way/screens/souls_screen.dart';
import 'package:orthodox_way/theme.dart';

final _cyrillic = RegExp(r'[А-Яа-яЁё]');

/// Every rendered Text string on screen (skips Text.rich, which these screens
/// don't use for the names).
Iterable<String> _texts(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data)
    .whereType<String>();

Future<void> _pump(WidgetTester tester, Widget home, Locale locale) async {
  // Tall enough that the whole feast list lays out — a lazy ListView would
  // otherwise leave later, possibly-untranslated names unbuilt and unchecked.
  tester.view.physicalSize = const Size(900, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(Brightness.light),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: locale,
    home: home,
  ));
  await tester.pumpAndSettle();
}

void main() {
  group('ContentL10n resolver', () {
    test('Russian returns the source string unchanged', () {
      const ru = ContentL10n('ru');
      expect(ru.tr('Рождество Христово'), 'Рождество Христово');
      expect(ru.tr('anything at all'), 'anything at all');
    });

    test('English returns ROCOR translations for known names', () {
      const en = ContentL10n('en');
      expect(en.tr('Рождество Христово'), 'The Nativity of Christ');
      expect(en.tr('Крещение Господне (Богоявление)'),
          'The Baptism of the Lord (Theophany)');
      expect(en.tr('Успение Пресвятой Богородицы'),
          'The Dormition of the Most Holy Theotokos');
      expect(en.tr('Димитриевская родительская суббота'),
          'Demetrius Saturday of the Dead');
    });

    test('Russian is the global fallback for anything untranslated', () {
      const en = ContentL10n('en');
      // A DB content string with no translation must degrade to Russian, not to
      // a blank or a key.
      expect(en.tr('Преподобного Серафима Саровского'),
          'Преподобного Серафима Саровского');
      expect(en.has('Преподобного Серафима Саровского'), isFalse);
      expect(en.has('Рождество Христово'), isTrue);
    });

    test('an unknown language also falls back to Russian', () {
      const xx = ContentL10n('sr');
      expect(xx.tr('Рождество Христово'), 'Рождество Христово');
    });
  });

  group('Праздники screen', () {
    testWidgets('shows no Russian in English mode', (tester) async {
      await _pump(tester, const HolidaysScreen(), const Locale('en'));
      // The one place a reader would expect the feast names translated.
      expect(find.text('The Nativity of Christ'), findsOneWidget);
      expect(find.text('Pascha. The Bright Resurrection of Christ'),
          findsOneWidget);
      for (final s in _texts(tester)) {
        expect(_cyrillic.hasMatch(s), isFalse,
            reason: 'untranslated in EN: "$s"');
      }
    });

    testWidgets('keeps the Russian names in Russian mode', (tester) async {
      await _pump(tester, const HolidaysScreen(), const Locale('ru'));
      expect(find.text('Рождество Христово'), findsOneWidget);
    });
  });

  group('Дни поминовения screen', () {
    testWidgets('shows no Russian in English mode', (tester) async {
      await _pump(tester, const SoulsScreen(), const Locale('en'));
      expect(find.text('Radonitsa (Commemoration of the Dead)'), findsOneWidget);
      for (final s in _texts(tester)) {
        expect(_cyrillic.hasMatch(s), isFalse,
            reason: 'untranslated in EN: "$s"');
      }
    });
  });
}
