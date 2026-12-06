// The code→label mappings that live outside the ARB (fasting degrees, theme
// modes, and the language option codes). Every value must map to a non-empty
// localized string in both languages — a missing arm would otherwise surface as
// a blank tile or legend entry.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/calendar/fast_degree.dart';
import 'package:orthodox_way/l10n/app_localizations.dart';
import 'package:orthodox_way/l10n/labels.dart';
import 'package:orthodox_way/settings_controller.dart';

void main() {
  for (final code in const ['en', 'ru']) {
    group('labels ($code)', () {
      late AppLocalizations l10n;
      setUp(() async {
        l10n = await AppLocalizations.delegate.load(Locale(code));
      });

      test('every fasting degree has a label short enough for the legend', () {
        for (final degree in FastDegree.values) {
          final label = fastDegreeLabel(l10n, degree);
          expect(label, isNotEmpty, reason: degree.name);
          // The month-grid legend is tight on a phone; a long label wraps badly.
          expect(label.length, lessThanOrEqualTo(14),
              reason: '"$label" ($code) will not wrap well on a phone');
        }
      });

      test('every theme mode has a label', () {
        for (final mode in ThemeMode.values) {
          expect(themeModeLabel(l10n, mode), isNotEmpty, reason: mode.name);
        }
      });

      test('every settings option code has a label', () {
        for (final c in SettingsController.interfaceOptions) {
          expect(interfaceLanguageLabel(l10n, c), isNotEmpty, reason: c);
        }
        for (final c in SettingsController.prayersOptions) {
          expect(prayersLanguageLabel(l10n, c), isNotEmpty, reason: c);
        }
        for (final c in SettingsController.bibleOptions) {
          expect(bibleTranslationLabel(l10n, c), isNotEmpty, reason: c);
        }
      });

      test('the two interface languages show their endonyms', () {
        // Endonyms are the same regardless of the active UI language.
        expect(interfaceLanguageLabel(l10n, 'ru'), 'Русский');
        expect(interfaceLanguageLabel(l10n, 'en'), 'English');
      });

      test('prayers and Bible labels carry a language-tag marker', () {
        // The picker groups variants under a short two-letter language tag
        // ("RU - …", "EN - …"), because a language can hold several — most
        // obviously Bible translations. Interface language is exempt: it is the
        // language itself, so a tag would just repeat it.
        final marker = RegExp(r'^[A-Z]{2} - .');
        for (final c in SettingsController.prayersOptions) {
          expect(prayersLanguageLabel(l10n, c), matches(marker), reason: c);
        }
        for (final c in SettingsController.bibleOptions) {
          expect(bibleTranslationLabel(l10n, c), matches(marker), reason: c);
        }
        expect(interfaceLanguageLabel(l10n, 'ru'), isNot(contains(' - ')));
      });

      test('the English prayers option reads "EN - Orloff/Hapgood/WEB"', () {
        // Not verbatim Jordanville: the ship-safe public-domain sources are
        // Orloff (the liturgical texts), Hapgood (the common prayers) and the
        // World English Bible (the selected psalms), named honestly (provenance
        // is also in the DB and THIRD-PARTY-LICENSES.txt).
        expect(prayersLanguageLabel(l10n, 'en'), 'EN - Orloff/Hapgood/WEB');
      });

      test('the English Bible option reads "EN - World English Bible"', () {
        // A proper name, identical in any interface (like the prayer variants).
        expect(bibleTranslationLabel(l10n, 'web'), 'EN - World English Bible');
      });
    });
  }
}
