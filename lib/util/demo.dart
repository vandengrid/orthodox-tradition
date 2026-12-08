/// Store-screenshot demo mode, driven entirely by compile-time `--dart-define`s
/// (see `tool/store/make_store_screenshots.ps1`). Without them every getter is a
/// constant "off" and a normal build behaves exactly as before.
///
/// * `DEMO_SCREEN` — `day` (the day, every section collapsed), `icon` (the day with the
///   icon of the day opened), `month` (the month grid), `prayers` (Morning
///   Prayers at the top).
/// * `DEMO_DATE` — the date shown, `yyyy-mm-dd`.
/// * `DEMO_LANG` — `ru` | `en`: interface and content languages.
/// * `DEMO_THEME` — `dark` | `light`.
/// * `DEMO_WIDTHS` — `<w>x<h>:<logical width>[:<top>:<bottom>],…`: a capture
///   of exactly w×h physical pixels is laid out at that logical width, with
///   those top/bottom system insets (status bar, gesture bar) — a real
///   device's (see `lib/widgets/demo_zoom.dart`); sizes not listed are left
///   alone.
///
/// The demo never writes preferences: everything is applied in memory, so
/// running a screenshot build leaves the machine's real settings untouched.
class Demo {
  const Demo._();

  static const screen = String.fromEnvironment('DEMO_SCREEN');
  static const _date = String.fromEnvironment('DEMO_DATE');
  static const lang = String.fromEnvironment('DEMO_LANG', defaultValue: 'ru');
  static const theme = String.fromEnvironment('DEMO_THEME', defaultValue: 'dark');
  static const _widths = String.fromEnvironment('DEMO_WIDTHS');

  /// The device a capture of [physicalWidth]×[physicalHeight] pixels stands
  /// for, or null when that size isn't listed in `DEMO_WIDTHS`.
  static DemoDevice? deviceFor(int physicalWidth, int physicalHeight) {
    const num = r'(\d+(?:\.\d+)?)';
    final pattern = RegExp('^\\s*(\\d+)x(\\d+):$num(?::$num:$num)?\\s*\$');
    for (final entry in _widths.split(',')) {
      final m = pattern.firstMatch(entry);
      if (m == null) continue;
      if ((int.parse(m[1]!) - physicalWidth).abs() <= 2 &&
          (int.parse(m[2]!) - physicalHeight).abs() <= 2) {
        return DemoDevice(
          logicalWidth: double.parse(m[3]!),
          insetTop: double.parse(m[4] ?? '0'),
          insetBottom: double.parse(m[5] ?? '0'),
        );
      }
    }
    return null;
  }

  static bool get enabled => screen.isNotEmpty;

  /// The date to open on, or null to open on today.
  static DateTime? get date => enabled && _date.isNotEmpty ? DateTime.parse(_date) : null;

  /// Off by default: the day shot shows every section collapsed, as the app
  /// opens on a phone. `DEMO_EXPAND_READINGS=true` opens the readings card.
  static const _expandReadings = bool.fromEnvironment('DEMO_EXPAND_READINGS');

  static bool get expandReadings => screen == 'day' && _expandReadings;

  /// The universal uid of Morning Prayers (the same in every language).
  static const morningPrayersUid = 'd1b1deda-f6e3-5fed-ab92-1a8218305f47';
}

/// A real device a store screenshot stands for: its logical width and its
/// top/bottom system insets (status bar, gesture bar / home indicator), in
/// logical pixels.
class DemoDevice {
  const DemoDevice({
    required this.logicalWidth,
    this.insetTop = 0,
    this.insetBottom = 0,
  });

  final double logicalWidth;
  final double insetTop;
  final double insetBottom;
}
