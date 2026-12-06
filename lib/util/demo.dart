/// Store-screenshot demo mode, driven entirely by compile-time `--dart-define`s
/// (see `tool/store/make_store_screenshots.ps1`). Without them every getter is a
/// constant "off" and a normal build behaves exactly as before.
///
/// * `DEMO_SCREEN` — `day` (the day, readings open), `icon` (the day with the
///   icon of the day opened), `month` (the month grid), `prayers` (Morning
///   Prayers at the top).
/// * `DEMO_DATE` — the date shown, `yyyy-mm-dd`.
/// * `DEMO_LANG` — `ru` | `en`: interface and content languages.
/// * `DEMO_THEME` — `dark` | `light`.
///
/// The demo never writes preferences: everything is applied in memory, so
/// running a screenshot build leaves the machine's real settings untouched.
class Demo {
  const Demo._();

  static const screen = String.fromEnvironment('DEMO_SCREEN');
  static const _date = String.fromEnvironment('DEMO_DATE');
  static const lang = String.fromEnvironment('DEMO_LANG', defaultValue: 'ru');
  static const theme = String.fromEnvironment('DEMO_THEME', defaultValue: 'dark');

  static bool get enabled => screen.isNotEmpty;

  /// The date to open on, or null to open on today.
  static DateTime? get date => enabled && _date.isNotEmpty ? DateTime.parse(_date) : null;

  static bool get expandReadings => screen == 'day';

  /// The universal uid of Morning Prayers (the same in every language).
  static const morningPrayersUid = 'd1b1deda-f6e3-5fed-ab92-1a8218305f47';
}
