import 'package:flutter/material.dart';

import '../calendar/fast_degree.dart';
import 'app_localizations.dart';

/// Localized labels for values that live outside the ARB as codes or enums —
/// the fasting degrees, the theme modes, and the language settings' option
/// codes. Kept in one place so a screen never re-implements the mapping.

String fastDegreeLabel(AppLocalizations l10n, FastDegree degree) =>
    switch (degree) {
      FastDegree.none => l10n.fastNone,
      FastDegree.noMeat => l10n.fastNoMeat,
      FastDegree.fish => l10n.fastFish,
      FastDegree.oil => l10n.fastOil,
      FastDegree.noOil => l10n.fastNoOil,
      FastDegree.dry => l10n.fastDry,
      FastDegree.total => l10n.fastTotal,
    };

String themeModeLabel(AppLocalizations l10n, ThemeMode mode) => switch (mode) {
      ThemeMode.light => l10n.themeLight,
      ThemeMode.dark => l10n.themeDark,
      ThemeMode.system => l10n.themeSystem,
    };

/// Interface-language option code (`system` | `ru` | `en`) → display name.
///
/// The two concrete languages show their endonyms (`Русский`, `English`) in any
/// interface, the way a language picker should; only `system` is translated.
String interfaceLanguageLabel(AppLocalizations l10n, String code) =>
    switch (code) {
      'ru' => l10n.languageRussian,
      'en' => l10n.languageEnglish,
      _ => l10n.languageSystemDefault,
    };

/// Prayers content-language code (`ru` | `cs`) → display marker, e.g.
/// `RU - Гражданский`.
///
/// A marker is a short parent-language tag plus the variant name. Several
/// variants deliberately share a tag — civil Russian and Church Slavonic are
/// both editions a Russian-speaking reader chooses between, so both read `RU`;
/// a future English set reads `EN`. The tag is a language code, shown the same
/// in any interface; only the variant name is translated.
String prayersLanguageLabel(AppLocalizations l10n, String code) =>
    switch (code) {
      'cs' => _marker('RU', l10n.prayersChurchSlavonic),
      'en' => _marker('EN', l10n.prayersHapgood),
      'jv' => _marker('EN', l10n.prayersJordanville),
      _ => _marker('RU', l10n.prayersCivil),
    };

/// Bible translation code → display marker, e.g. `RU - Синодальный перевод` or
/// `EN - World English Bible`. Same marker scheme as the prayers languages —
/// the tag is a language code shown identically in any interface; only the
/// translation name is localized.
String bibleTranslationLabel(AppLocalizations l10n, String code) =>
    switch (code) {
      'brenton_kjv' => _marker('EN', l10n.bibleBrentonKjv),
      'web' => _marker('EN', l10n.bibleWeb),
      _ => _marker('RU', l10n.bibleSynodal),
    };

/// Composes a `TAG - Name` language marker. The tag groups the variants of one
/// language (RU, EN, …); the name distinguishes them within it.
String _marker(String tag, String name) => '$tag - $name';
