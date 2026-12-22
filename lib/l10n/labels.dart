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

/// A content language's name for the life reader's language switch: the
/// interface's own names for ru/en, an endonym for any other language whose
/// texts ship before (or without) an interface in it, and the upper-case code
/// as the last resort — never "System default".
String contentLanguageLabel(AppLocalizations l10n, String code) =>
    switch (code) {
      'ru' => l10n.languageRussian,
      'en' => l10n.languageEnglish,
      _ => kLanguageEndonyms[code] ?? code.toUpperCase(),
    };

/// Endonyms for content languages without an interface translation yet.
const kLanguageEndonyms = <String, String>{
  'bg': 'Български',
  'de': 'Deutsch',
  'el': 'Ελληνικά',
  'es': 'Español',
  'fr': 'Français',
  'ka': 'ქართული',
  'pl': 'Polski',
  'ro': 'Română',
  'sr': 'Српски',
  'uk': 'Українська',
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

/// The settings label for a fasting rule (see `FastRule`).
String fastRuleLabel(AppLocalizations l10n, String code) => switch (code) {
      'typikon' => l10n.fastRuleTypikon,
      _ => l10n.fastRuleMp,
    };

/// Composes a `TAG - Name` language marker. The tag groups the variants of one
/// language (RU, EN, …); the name distinguishes them within it.
String _marker(String tag, String name) => '$tag - $name';


/// The notice shown above a text produced by our (AI-assisted) translation
/// (`ai_translation = 'y'`), in the language of the text itself, not of the
/// interface: a Russian translation carries the Russian notice, every other
/// language the English one until it has its own.
({String badge, String details}) aiTranslationNotice(String lang) => switch (lang) {
      'ru' => (
          badge: 'Переведено ИИ, ожидает проверки редактором',
          details: 'Статья переведена с использованием передового агентного ИИ, '
              'разработанного компанией Vandengrid LLC, который обеспечивает '
              'единообразие терминологии, сохранение стиля оригинала и '
              'последовательность в передаче имён и географических названий. '
              'Такой подход выходит за рамки традиционного машинного перевода и '
              'позволяет получать качественные, связные переводы. Тем не менее '
              'ИИ может допускать ошибки, и мы считаем своим долгом предупредить '
              'об этом читателя.',
        ),
      _ => (
          badge: 'AI-translated, pending human review',
          details: 'This article was translated using an advanced agentic AI '
              'approach developed by Vandengrid LLC, designed to ensure '
              'consistent terminology, fidelity to the original style, and '
              'uniform rendering of personal and geographical names. The result '
              'goes beyond conventional machine translation, aiming to provide a '
              'high-quality, coherent translation. However, AI can still make '
              'mistakes, and we consider it our duty to make readers aware of this.',
        ),
    };
