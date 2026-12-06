import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/database.dart';

/// Inflates the bundled `calendar.db.gz` into a temp directory and opens it.
///
/// Deliberately independent of machine state: the earlier version looked for the
/// copy the app inflates under `%APPDATA%`, so the only test with real-data
/// coverage silently skipped on a fresh clone and on every non-Windows host —
/// exactly the test you least want to lose.
///
/// The inflated file (~73 MB) is cached between runs and re-inflated only when
/// the compressed asset changes.
class TestDatabase {
  static const _asset = 'assets/db/calendar.db.gz';

  static String? _path;

  /// Absolute path to the inflated database, inflating it on first call.
  ///
  /// `flutter test` runs test files concurrently, and every file that needs real
  /// data wants this same path. Writing straight to it meant one file opened a
  /// half-written database while another was still inflating — reliably
  /// reproducible with a cold cache, and reported as the useless
  /// `no such table: prayers_ru_pr`.
  ///
  /// So each caller inflates to a private file and then *publishes* it with a
  /// rename, which is atomic. Whoever loses the race throws its copy away and
  /// waits for the winner's. The size stamp is written only after the database is
  /// in place, so it is a true "this file is complete" signal.
  static Future<String> path() async {
    if (_path != null) return _path!;
    TestWidgetsFlutterBinding.ensureInitialized();

    final sep = Platform.pathSeparator;
    final dir = Directory('${Directory.systemTemp.path}${sep}orthodox_way_test_db');
    await dir.create(recursive: true);
    final db = File('${dir.path}${sep}calendar.db');
    final stamp = File('${dir.path}${sep}asset.size');

    final compressed = await rootBundle.load(_asset);
    final expected = '${compressed.lengthInBytes}';

    Future<bool> isPublished() async =>
        await db.exists() &&
        await stamp.exists() &&
        (await stamp.readAsString()).trim() == expected;

    if (await isPublished()) return _path = db.path;

    final part = File('${dir.path}${sep}calendar.$pid.'
        '${DateTime.now().microsecondsSinceEpoch}.part');
    try {
      final bytes = compressed.buffer.asUint8List(
        compressed.offsetInBytes,
        compressed.lengthInBytes,
      );
      await part.writeAsBytes(gzip.decode(bytes), flush: true);

      if (!await isPublished()) {
        // Windows cannot rename onto an existing file, so clear a stale copy
        // first. Any failure here means another caller got there first, which is
        // fine — the wait below picks up its copy.
        try {
          if (await db.exists()) await db.delete();
          await part.rename(db.path);
          await stamp.writeAsString(expected, flush: true);
        } catch (_) {
          // Lost the race; fall through to waiting.
        }
      }
    } finally {
      if (await part.exists()) {
        try {
          await part.delete();
        } catch (_) {
          // Best effort: a leftover .part only costs disk in the temp dir.
        }
      }
    }

    final deadline = DateTime.now().add(const Duration(minutes: 3));
    while (!await isPublished()) {
      if (DateTime.now().isAfter(deadline)) {
        throw StateError('Timed out waiting for ${db.path} to be inflated');
      }
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }

    return _path = db.path;
  }

  /// Opens the inflated database on the production singleton.
  static Future<void> open() async {
    await AppDatabase.instance.openFile(await path());
  }
}
