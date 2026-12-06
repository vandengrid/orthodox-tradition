import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Reads the platform's version string, e.g. `1.0.0`.
typedef VersionSource = Future<String> Function();

Future<String> _fromPlatform() async =>
    (await PackageInfo.fromPlatform()).version;

/// The app's version, read once at bootstrap from the installed package (so it
/// follows `version:` in pubspec.yaml and the store build, never a hardcoded
/// copy).
///
/// [load] runs beside the other bootstrap loads in `main.dart`. Widget tests
/// never call it, so they never touch the plugin channel: they pass a version to
/// the screen directly, or see [current] as null.
class AppVersion {
  AppVersion._();

  static String? _current;

  /// The version string, or null before [load] has run or when the platform
  /// could not report it.
  static String? get current => _current;

  /// Reads the version from [source] (the installed package by default).
  ///
  /// Fail-soft: an error leaves [current] null, so the About screen simply
  /// leaves the version out instead of the app failing to start.
  static Future<void> load({VersionSource? source}) async {
    try {
      final version = await (source ?? _fromPlatform)();
      _current = version.isEmpty ? null : version;
    } catch (_) {
      _current = null;
    }
  }

  @visibleForTesting
  static void debugReset() => _current = null;
}
