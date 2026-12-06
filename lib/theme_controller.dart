import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Day/Night mode selection, mirroring the original app's "Режим День/Ночь"
/// option. The choice is persisted so it survives a restart.
class ThemeController extends ChangeNotifier {
  ThemeController._();

  static final ThemeController instance = ThemeController._();

  static const prefKey = 'theme_mode';

  ThemeMode _mode = ThemeMode.system;

  /// Currently selected mode. Defaults to [ThemeMode.system] until [load] runs.
  ThemeMode get mode => _mode;

  /// Reads the stored preference.
  ///
  /// Never throws: an unreadable preference store degrades to
  /// [ThemeMode.system] rather than taking down the launch path.
  Future<void> load() async {
    ThemeMode stored;
    try {
      final prefs = await SharedPreferences.getInstance();
      stored = decode(prefs.getString(prefKey));
    } catch (error) {
      debugPrint('STATUS: theme mode unreadable, following the system ($error)');
      stored = ThemeMode.system;
    }
    if (stored == _mode) return;
    _mode = stored;
    notifyListeners();
  }

  /// Applies [mode] for this session only, without persisting it (the
  /// store-screenshot demo, see `lib/util/demo.dart`).
  void overrideForDemo(ThemeMode mode) {
    _mode = mode;
    notifyListeners();
  }

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    // Notify first so the UI reacts to the tap immediately; the write is not on
    // the critical path for the current session.
    _mode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefKey, encode(mode));
    } catch (error, stack) {
      // Fail soft, but not silently: the choice still applies for this session,
      // it just will not survive a restart.
      debugPrint('STATUS: theme mode not persisted ($error)');
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'orthodox_way',
        context: ErrorDescription('persisting the day/night mode'),
        silent: true,
      ));
    }
  }

  /// Flips between the day and night themes.
  ///
  /// [current] is the brightness on screen right now, so the first tap while
  /// still on [ThemeMode.system] moves away from what the user is looking at
  /// rather than to an arbitrary side.
  Future<void> toggle(Brightness current) =>
      setMode(current == Brightness.dark ? ThemeMode.light : ThemeMode.dark);

  static ThemeMode decode(String? value) => switch (value) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  static String encode(ThemeMode mode) => switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      };

  /// Drops the in-memory selection so each test starts from the default.
  @visibleForTesting
  void resetForTest() {
    if (_mode == ThemeMode.system) return;
    _mode = ThemeMode.system;
    notifyListeners();
  }
}
