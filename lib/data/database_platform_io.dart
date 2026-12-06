import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _dbFileName = 'calendar.db';
const _versionFileName = 'calendar.db.version';

/// Inflates [assetGz] into the app's support directory when the copy there is
/// missing or older than [version], then opens it.
Future<Database> openBundledDatabase(
    {required String assetGz, required int version}) async {
  _ensureFactory();
  final dir = await getApplicationSupportDirectory();
  final file = File(p.join(dir.path, _dbFileName));
  final versionFile = File(p.join(dir.path, _versionFileName));

  final missing = !await file.exists() || await file.length() == 0;
  if (missing || await _readVersion(versionFile) != version) {
    await _inflateAsset(assetGz, file);
    await versionFile.writeAsString('$version', flush: true);
  }
  return openDatabase(file.path, readOnly: false);
}

/// Opens an existing database file directly (tests).
Future<Database> openDatabaseFile(String path, {bool readOnly = false}) {
  _ensureFactory();
  return openDatabase(path, readOnly: readOnly);
}

/// Desktop platforms need the FFI factory.
void _ensureFactory() {
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
}

Future<int?> _readVersion(File versionFile) async {
  if (!await versionFile.exists()) return null;
  return int.tryParse((await versionFile.readAsString()).trim());
}

Future<void> _inflateAsset(String assetGz, File target) async {
  final data = await rootBundle.load(assetGz);
  final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  // Off the UI thread: inflating ~18 MB into ~83 MB takes seconds on a phone,
  // and done here it froze the splash (hundreds of skipped frames) on the
  // first launch and after every database version change.
  final inflated = await Isolate.run(() => gzip.decode(bytes));
  await target.create(recursive: true);
  await target.writeAsBytes(inflated, flush: true);
}
