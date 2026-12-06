import 'package:flutter/widgets.dart';

/// Locale-aware resolver for bundled **content** strings that are authored in
/// Russian in the source (feast names, days of remembrance) and shipped
/// RU-only in the database.
///
/// **Russian is the global fallback.** Any string without a translation in the
/// active language renders in Russian — so a partially-translated language, or
/// DB content that has no translation at all, degrades to Russian rather than to
/// a blank or a key. This is the same "RU is the source of truth, everything
/// else is an overlay" rule the whole app follows.
///
/// Keyed by the Russian source string itself, so a screen localizes at the point
/// of display — `ContentL10n.of(context).tr(ruName)` — without threading
/// translation keys through the data model. Adding a language is one entry in
/// [_byLanguage]; adding a translation is one line. This is the seam a larger,
/// asset- or database-backed content store would slot behind without changing a
/// single call site.
///
/// The English feast and remembrance names follow ROCOR / Jordanville
/// (Slavic-tradition) English usage — "Theophany", "the Meeting of the Lord",
/// "the Exaltation of the Cross", "the Dormition of the Most Holy Theotokos".
class ContentL10n {
  final String languageCode;

  const ContentL10n(this.languageCode);

  factory ContentL10n.of(BuildContext context) =>
      ContentL10n(Localizations.localeOf(context).languageCode);

  /// The [russian] source string translated into the active language, or the
  /// Russian itself when no translation exists (the global fallback).
  String tr(String russian) {
    if (languageCode == 'ru') return russian;
    return _byLanguage[languageCode]?[russian] ?? russian;
  }

  /// Whether [languageCode] has a translation for [russian]. Exposed for the
  /// coverage test that guards against a half-translated screen.
  bool has(String russian) =>
      languageCode == 'ru' || (_byLanguage[languageCode]?.containsKey(russian) ?? false);

  static const Map<String, Map<String, String>> _byLanguage = {
    'en': _en,
  };

  // The immovable and movable great feasts (see holidays_screen.dart /
  // pascha.dart) and the days of remembrance (souls_screen.dart), keyed by their
  // Russian source string. Shared names (Радоница, the Trinity/Meatfare
  // Saturdays) appear once.
  static const Map<String, String> _en = {
    // Immovable great feasts.
    'Рождество Христово': 'The Nativity of Christ',
    'Обрезание Господне. Свт. Василия Великого':
        'The Circumcision of the Lord. St Basil the Great',
    'Крещение Господне (Богоявление)': 'The Baptism of the Lord (Theophany)',
    'Сретение Господне': 'The Meeting of the Lord',
    'Благовещение Пресвятой Богородицы':
        'The Annunciation of the Most Holy Theotokos',
    'Рождество Иоанна Предтечи': 'The Nativity of St John the Forerunner',
    'Святых апостолов Петра и Павла': 'The Holy Apostles Peter and Paul',
    'Преображение Господне': 'The Transfiguration of the Lord',
    'Успение Пресвятой Богородицы': 'The Dormition of the Most Holy Theotokos',
    'Усекновение главы Иоанна Предтечи':
        'The Beheading of St John the Forerunner',
    'Рождество Пресвятой Богородицы': 'The Nativity of the Most Holy Theotokos',
    'Воздвижение Креста Господня': 'The Exaltation of the Cross',
    'Покров Пресвятой Богородицы': 'The Protection of the Most Holy Theotokos',
    'Введение во храм Пресвятой Богородицы':
        'The Entry of the Most Holy Theotokos into the Temple',
    // Movable feasts (offsets from Pascha).
    'Неделя о мытаре и фарисее': 'Sunday of the Publican and the Pharisee',
    'Неделя о блудном сыне': 'Sunday of the Prodigal Son',
    'Вселенская родительская (мясопустная) суббота':
        'Meatfare Saturday of the Dead (Universal Commemoration)',
    'Неделя мясопустная (о Страшном Суде)':
        'Meatfare Sunday (of the Last Judgment)',
    'Неделя сыропустная (Прощёное воскресенье)':
        'Cheesefare Sunday (Forgiveness Sunday)',
    'Начало Великого поста': 'The Beginning of Great Lent',
    'Вход Господень в Иерусалим (Вербное воскресенье)':
        'The Entry of the Lord into Jerusalem (Palm Sunday)',
    // The Paschalion (pascha.dart movableGreatFeasts) keys Palm Sunday by the
    // bare name; keep both so the day-view/month-grid injection localizes it.
    'Вход Господень в Иерусалим':
        'The Entry of the Lord into Jerusalem (Palm Sunday)',
    'Великий Четверг': 'Great and Holy Thursday',
    'Великая Пятница': 'Great and Holy Friday',
    'Великая Суббота': 'Great and Holy Saturday',
    'Пасха. Светлое Христово Воскресение':
        'Pascha. The Bright Resurrection of Christ',
    'Радоница': 'Radonitsa (Commemoration of the Dead)',
    'Преполовение Пятидесятницы': 'Mid-Pentecost',
    'Вознесение Господне': 'The Ascension of the Lord',
    'Троицкая родительская суббота': 'Trinity Saturday of the Dead',
    'День Святой Троицы. Пятидесятница':
        'Pentecost. The Day of the Holy Trinity',
    'День Святого Духа': 'The Day of the Holy Spirit',
    'Неделя всех святых': 'Sunday of All Saints',
    // Days of remembrance.
    'Суббота 2-й седмицы Великого поста':
        'Saturday of the 2nd Week of Great Lent',
    'Суббота 3-й седмицы Великого поста':
        'Saturday of the 3rd Week of Great Lent',
    'Суббота 4-й седмицы Великого поста':
        'Saturday of the 4th Week of Great Lent',
    'Поминовение усопших воинов': 'Commemoration of the Departed Soldiers',
    'Димитриевская родительская суббота': 'Demetrius Saturday of the Dead',
  };
}
