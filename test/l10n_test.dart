// Localization coverage: the two message catalogues stay in lockstep, and the
// generated AppLocalizations actually resolves both languages to different text.
//
// The parity check is the load-bearing one — a key added to the template but not
// translated (or vice versa) is exactly the silent gap "generic localization"
// is supposed to prevent, and gen_l10n fills a missing translation from the
// template rather than failing.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/l10n/app_localizations.dart';

Set<String> _messageKeys(String arbPath) {
  final json = jsonDecode(File(arbPath).readAsStringSync()) as Map<String, dynamic>;
  // Message keys only: drop @@locale and every @-prefixed metadata entry.
  return json.keys.where((k) => !k.startsWith('@')).toSet();
}

void main() {
  test('en and ru define exactly the same message keys', () {
    final en = _messageKeys('lib/l10n/app_en.arb');
    final ru = _messageKeys('lib/l10n/app_ru.arb');

    expect(ru.difference(en), isEmpty,
        reason: 'ru has keys the template lacks');
    expect(en.difference(ru), isEmpty,
        reason: 'these template keys are untranslated in ru: '
            '${en.difference(ru)}');
  });

  test('supportedLocales are exactly Russian and English', () {
    expect(AppLocalizations.supportedLocales.map((l) => l.languageCode).toSet(),
        {'en', 'ru'});
  });

  test('each language resolves to its own text', () async {
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    final ru = await AppLocalizations.delegate.load(const Locale('ru'));

    expect(en.appName, 'Orthodox Tradition');
    expect(ru.appName, 'Православная Традиция');
    expect(en.navSettings, 'Settings');
    expect(ru.navSettings, 'Настройки');
    // A placeholder message still interpolates in both languages.
    expect(en.holidaysPascha('12 April'), 'Pascha — 12 April');
    expect(ru.holidaysPascha('12 апреля'), 'Пасха — 12 апреля');
  });

  test('the Russian catalogue keeps the exact legacy strings', () async {
    // These are asserted verbatim elsewhere (drawer, about, day view); pin them
    // here too so a well-meaning reword cannot silently break those tests.
    final ru = await AppLocalizations.delegate.load(const Locale('ru'));
    expect(ru.navCalendar, 'Календарь');
    expect(ru.navAbout, 'О программе');
    expect(ru.themeModeTitle, 'Режим День/Ночь');
    expect(ru.noDataForDate, 'Нет данных на эту дату.');
  });
}
