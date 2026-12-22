import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'calendar/fast_rule.dart';

/// Persisted app settings that are not the day/night theme (which stays in
/// [ThemeController]): the interface language, and the *default* languages the
/// prayer book and Bible open in.
///
/// Three separate axes on purpose — they are different kinds of thing — but the
/// interface leads: changing it preselects the matching prayers + Bible defaults
/// (see [contentDefaults] and [setInterfaceLanguage]), while each stays
/// independently editable afterwards.
///
/// - **Interface** drives [MaterialApp.locale] and the whole UI chrome. A real
///   [Locale]; `system` follows the device.
/// - **Prayers** is the default the Молитвослов screen opens in; the in-screen
///   language switch is a transient per-visit override and does not change it.
/// - **Bible** selects the translation. One option ships today (Synodal); the
///   axis exists so a second translation is a new option and a data column, not
///   a new mechanism.
///
/// Structured like [ThemeController]: a persisted singleton that fails soft —
/// an unreadable store degrades to the defaults rather than taking down launch,
/// and a failed write still applies for the session.
class SettingsController extends ChangeNotifier {
  SettingsController._();

  static final SettingsController instance = SettingsController._();

  static const interfaceKey = 'interface_language';
  static const prayersKey = 'prayers_language';
  static const bibleKey = 'bible_translation';
  static const fastRuleKey = 'fast_rule';

  /// Whether the first-run language chooser has been completed. Stored so the
  /// welcome modal shows exactly once — on the very first launch — and never
  /// again unless the store is wiped (a reinstall, or cleared browser storage on
  /// the web). A plain persisted boolean is the whole mechanism.
  static const onboardingKey = 'onboarding_complete';

  /// Reading-area preferences: a user multiplier on the reader body font (on top
  /// of the baked-in [kContentFontScale] calibration) and the line spacing. Both
  /// apply to the prayer and Bible readers; the per-view A−/A+ buttons still nudge
  /// the size transiently on top of the font multiplier.
  static const readerFontKey = 'reader_font_scale';
  static const readerLineHeightKey = 'reader_line_height';

  static const double readerFontScaleDefault = 1.0;
  static const double readerLineHeightDefault = 1.4;
  static const double readerFontScaleMin = 0.8;
  static const double readerFontScaleMax = 1.6;
  static const double readerLineHeightMin = 1.1;
  static const double readerLineHeightMax = 2.2;

  /// Screen-timeout override: how many minutes to keep the screen awake
  /// (overriding a shorter system dim/sleep timeout) while the app is in use.
  /// **0 means "follow the system"** — no override at all; 1..5 keeps the screen
  /// on for that many minutes after the last interaction. See
  /// [screenTimeoutMinutes] and `lib/widgets/screen_wake.dart`.
  static const screenTimeoutKey = 'screen_timeout_minutes';
  static const int screenTimeoutDefault = 0; // 0 = System
  static const int screenTimeoutMin = 0;
  static const int screenTimeoutMax = 5;

  /// Interface language codes. `system` follows the device locale.
  static const interfaceOptions = ['system', 'ru', 'en'];

  /// Prayer-book content languages: civil Russian, Church Slavonic, and a
  /// partial English set (public-domain Hapgood text; Russian is the fallback
  /// for any prayer not yet in English).
  static const prayersOptions = ['ru', 'cs', 'en', 'jv'];

  /// Bible translations: the Russian Synodal text, Brenton's Septuagint with the
  /// King James New Testament, and the public-domain World English Bible (with
  /// Deuterocanon). Each is a data table set (`bible` / `bible_book` for
  /// Synodal, `bible_bk` / `bible_book_bk` for Brenton/KJV, `bible_en` /
  /// `bible_book_en` for the WEB) chosen
  /// by this option — the same "new option + new columns, not a new mechanism"
  /// seam the axis was built for.
  static const bibleOptions = ['synodal', 'brenton_kjv', 'web'];

  /// Fasting practices the calendar can follow (see [FastRule]): the Typikon
  /// itself (the default), or the Moscow Patriarchate's official grid.
  static const fastRuleOptions = FastRule.options;

  /// The content languages that best match each interface language: the
  /// prayer-book default, the Bible translation and the fasting practice.
  /// Changing the interface language preselects these (each stays overridable
  /// afterwards). Russian
  /// prayers default to the civil (Гражданский) text, not Church Slavonic. A
  /// plain table so adding a language is one row, not new logic — keyed by
  /// content-language code (`system` resolves to one of these via the device
  /// locale, see [_contentLanguageFor]).
  static const contentDefaults =
      <String, ({String prayers, String bible, String fast})>{
    'ru': (prayers: 'ru', bible: 'synodal', fast: FastRule.typikon),
    'en': (prayers: 'jv', bible: 'brenton_kjv', fast: FastRule.typikon),
  };

  String _interfaceLanguage = 'system';
  String _prayersLanguage = 'ru';
  String _bibleTranslation = 'synodal';
  String _fastRule = FastRule.typikon;
  bool _onboardingComplete = false;
  double _readerFontScale = readerFontScaleDefault;
  double _readerLineHeight = readerLineHeightDefault;
  int _screenTimeoutMinutes = screenTimeoutDefault;

  /// `system` | `ru` | `en`.
  String get interfaceLanguage => _interfaceLanguage;

  /// `ru` (civil) | `cs` (Church Slavonic).
  String get prayersLanguage => _prayersLanguage;

  /// `synodal` (Russian) | `brenton_kjv` (Brenton's Septuagint + the KJV New
  /// Testament; the English default) | `web` (World English Bible).
  String get bibleTranslation => _bibleTranslation;

  /// `typikon` (the Typikon itself; the default for every interface) | `mp`
  /// (the Moscow Patriarchate's official grid). See [FastRule].
  String get fastRule => _fastRule;

  /// Whether to show the first-run language chooser. True until
  /// [completeOnboarding] records that it has been dismissed. On a launch with an
  /// unreadable store it stays true, so a returning user might see it once more
  /// rather than a first-run user never seeing it at all — the safe direction.
  bool get needsOnboarding => !_onboardingComplete;

  /// The user's reader body-font multiplier (see [readerFontKey]).
  double get readerFontScale => _readerFontScale;

  /// The user's reader line spacing (text height factor, see [readerLineHeightKey]).
  double get readerLineHeight => _readerLineHeight;

  /// The screen-timeout override in minutes (see [screenTimeoutKey]). 0 means
  /// "follow the system" (no override); 1..5 keeps the screen awake that long.
  int get screenTimeoutMinutes => _screenTimeoutMinutes;

  /// Whether the reading settings are both at their defaults — drives whether the
  /// "reset to defaults" control has anything to do.
  bool get readerSettingsAreDefault =>
      _readerFontScale == readerFontScaleDefault &&
      _readerLineHeight == readerLineHeightDefault;

  /// The locale for [MaterialApp.locale]: `null` follows the system, letting
  /// [MaterialApp.supportedLocales] resolve it.
  Locale? get locale => switch (_interfaceLanguage) {
        'ru' => const Locale('ru'),
        'en' => const Locale('en'),
        _ => null,
      };

  /// Reads the stored preferences. Never throws.
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _interfaceLanguage =
          _clamp(prefs.getString(interfaceKey), interfaceOptions, 'system');
      // A content axis the reader never chose follows the interface (an English
      // device opens the Jordanville prayers and Brenton/KJV, not the Synodal); a stored
      // choice always wins.
      final content = contentDefaults[_contentLanguageFor(_interfaceLanguage)]!;
      _prayersLanguage =
          _clamp(prefs.getString(prayersKey), prayersOptions, content.prayers);
      _bibleTranslation =
          _clamp(prefs.getString(bibleKey), bibleOptions, content.bible);
      _fastRule =
          _clamp(prefs.getString(fastRuleKey), fastRuleOptions, content.fast);
      _onboardingComplete = prefs.getBool(onboardingKey) ?? false;
      _readerFontScale = _clampDouble(prefs.getDouble(readerFontKey),
          readerFontScaleMin, readerFontScaleMax, readerFontScaleDefault);
      _readerLineHeight = _clampDouble(prefs.getDouble(readerLineHeightKey),
          readerLineHeightMin, readerLineHeightMax, readerLineHeightDefault);
      _screenTimeoutMinutes = _clampInt(prefs.getInt(screenTimeoutKey),
          screenTimeoutMin, screenTimeoutMax, screenTimeoutDefault);
    } catch (error) {
      debugPrint('STATUS: settings unreadable, using defaults ($error)');
      _interfaceLanguage = 'system';
      final content = contentDefaults[_contentLanguageFor('system')]!;
      _prayersLanguage = content.prayers;
      _bibleTranslation = content.bible;
      _fastRule = content.fast;
      _onboardingComplete = false;
      _readerFontScale = readerFontScaleDefault;
      _readerLineHeight = readerLineHeightDefault;
      _screenTimeoutMinutes = screenTimeoutDefault;
    }
    notifyListeners();
  }

  /// Records that the first-run language chooser has been dismissed, so it never
  /// shows again (see [needsOnboarding]). Applies immediately; the write is
  /// off the critical path and fails soft like the other setters.
  Future<void> completeOnboarding() async {
    if (_onboardingComplete) return;
    _onboardingComplete = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(onboardingKey, true);
    } catch (error, stack) {
      debugPrint('STATUS: onboarding flag not persisted ($error)');
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'orthodox_way',
        context: ErrorDescription('persisting the onboarding-complete flag'),
        silent: true,
      ));
    }
  }

  /// Sets the interface language and **preselects** the prayer-book and Bible
  /// languages and the fasting practice that match it (from [contentDefaults]) — only when the interface
  /// actually changes, so it never clobbers a manual override on a no-op set, and
  /// never runs at load time (a persisted choice survives a restart). Each
  /// content axis stays independently editable afterwards.
  Future<void> setInterfaceLanguage(String value) async {
    final changed =
        interfaceOptions.contains(value) && value != _interfaceLanguage;
    await _set(interfaceKey, interfaceOptions, value, () => _interfaceLanguage,
        (v) => _interfaceLanguage = v);
    if (!changed) return;
    final defaults = contentDefaults[_contentLanguageFor(value)]!;
    await setPrayersLanguage(defaults.prayers);
    await setBibleTranslation(defaults.bible);
    await setFastRule(defaults.fast);
  }

  /// The device locale `system` resolves to. A seam so tests can pin a device
  /// language (the test binding's simulated locale does not reach
  /// [PlatformDispatcher.instance]).
  @visibleForTesting
  static Locale Function() deviceLocale = _platformLocale;

  static Locale _platformLocale() => PlatformDispatcher.instance.locale;

  /// The concrete content language for an interface selection: `system` resolves
  /// to the device locale, falling back to Russian (the app's primary language)
  /// when the device is neither Russian nor English. Always a key of
  /// [contentDefaults].
  String _contentLanguageFor(String interface) {
    final code =
        interface == 'system' ? deviceLocale().languageCode : interface;
    return contentDefaults.containsKey(code) ? code : 'ru';
  }

  /// Applies [language] (`ru` | `en`) to the interface and both content axes
  /// for this session only, with the first-run chooser dismissed and nothing
  /// persisted (the store-screenshot demo, see `lib/util/demo.dart`).
  void overrideForDemo(String language) {
    _interfaceLanguage = language;
    final content = contentDefaults[_contentLanguageFor(language)]!;
    _prayersLanguage = content.prayers;
    _bibleTranslation = content.bible;
    _fastRule = content.fast;
    _onboardingComplete = true;
    notifyListeners();
  }

  Future<void> setPrayersLanguage(String value) =>
      _set(prayersKey, prayersOptions, value, () => _prayersLanguage,
          (v) => _prayersLanguage = v);

  Future<void> setBibleTranslation(String value) =>
      _set(bibleKey, bibleOptions, value, () => _bibleTranslation,
          (v) => _bibleTranslation = v);

  Future<void> setFastRule(String value) =>
      _set(fastRuleKey, fastRuleOptions, value, () => _fastRule,
          (v) => _fastRule = v);

  Future<void> setReaderFontScale(double value) => _setDouble(
      readerFontKey, value, readerFontScaleMin, readerFontScaleMax,
      () => _readerFontScale, (v) => _readerFontScale = v);

  Future<void> setReaderLineHeight(double value) => _setDouble(
      readerLineHeightKey, value, readerLineHeightMin, readerLineHeightMax,
      () => _readerLineHeight, (v) => _readerLineHeight = v);

  /// Sets the screen-timeout override, clamped to [screenTimeoutMin]..
  /// [screenTimeoutMax] minutes (0 = follow the system).
  Future<void> setScreenTimeoutMinutes(int value) async {
    final clamped = value.clamp(screenTimeoutMin, screenTimeoutMax);
    if (clamped == _screenTimeoutMinutes) return;
    _screenTimeoutMinutes = clamped;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(screenTimeoutKey, clamped);
    } catch (error, stack) {
      debugPrint('STATUS: setting "$screenTimeoutKey" not persisted ($error)');
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'orthodox_way',
        context: ErrorDescription('persisting the "$screenTimeoutKey" setting'),
        silent: true,
      ));
    }
  }

  /// Restores the reading font and line spacing to their defaults.
  Future<void> resetReaderSettings() async {
    await setReaderFontScale(readerFontScaleDefault);
    await setReaderLineHeight(readerLineHeightDefault);
  }

  /// One code out of [options], falling back to [fallback] for a missing or
  /// unrecognised stored value — the same "unknown decodes to the default" rule
  /// [ThemeController] uses, so a corrupt or future value never wedges the app.
  static String _clamp(String? value, List<String> options, String fallback) =>
      options.contains(value) ? value! : fallback;

  /// A stored double bounded to [min]..[max], falling back for a missing or
  /// not-a-number value — the numeric sibling of [_clamp].
  static double _clampDouble(
          double? value, double min, double max, double fallback) =>
      (value == null || value.isNaN) ? fallback : value.clamp(min, max);

  /// A stored int bounded to [min]..[max], falling back for a missing value —
  /// the integer sibling of [_clampDouble].
  static int _clampInt(int? value, int min, int max, int fallback) =>
      value == null ? fallback : value.clamp(min, max);

  /// Applies and persists a bounded double, mirroring [_set]: apply and notify
  /// first, then write off the critical path, failing soft.
  Future<void> _setDouble(
    String key,
    double value,
    double min,
    double max,
    double Function() get,
    void Function(double) put,
  ) async {
    final clamped = value.clamp(min, max).toDouble();
    if (clamped == get()) return;
    put(clamped);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(key, clamped);
    } catch (error, stack) {
      debugPrint('STATUS: setting "$key" not persisted ($error)');
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'orthodox_way',
        context: ErrorDescription('persisting the "$key" setting'),
        silent: true,
      ));
    }
  }

  Future<void> _set(
    String key,
    List<String> options,
    String value,
    String Function() get,
    void Function(String) put,
  ) async {
    if (!options.contains(value) || value == get()) return;
    // Apply and notify first; the write is not on the critical path.
    put(value);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (error, stack) {
      // Fail soft, but not silently: the choice holds for the session, it just
      // will not survive a restart.
      debugPrint('STATUS: setting "$key" not persisted ($error)');
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'orthodox_way',
        context: ErrorDescription('persisting the "$key" setting'),
        silent: true,
      ));
    }
  }

  /// Resets in-memory selections so each test starts from the defaults.
  @visibleForTesting
  void resetForTest() {
    _interfaceLanguage = 'system';
    _prayersLanguage = 'ru';
    _bibleTranslation = 'synodal';
    _fastRule = FastRule.typikon;
    _onboardingComplete = false;
    _readerFontScale = readerFontScaleDefault;
    _readerLineHeight = readerLineHeightDefault;
    _screenTimeoutMinutes = screenTimeoutDefault;
    notifyListeners();
  }
}
