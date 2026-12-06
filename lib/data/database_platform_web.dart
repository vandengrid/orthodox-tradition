import 'dart:typed_data';

import 'package:archive/archive.dart' show GZipDecoder;
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

const _dbName = 'calendar.db';
const _versionKey = 'calendar_db_version';

/// The web: SQLite runs as WebAssembly in a shared worker and keeps the
/// database in the browser's IndexedDB. The bundled asset is written there on
/// the first visit and again whenever [version] changes; later visits open the
/// stored copy straight away.
Future<Database> openBundledDatabase(
    {required String assetGz, required int version}) async {
  final factory = databaseFactoryFfiWeb;
  databaseFactory = factory;
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getInt(_versionKey) != version ||
      !await factory.databaseExists(_dbName)) {
    final data = await rootBundle.load(assetGz);
    final gz = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    final bytes = Uint8List.fromList(GZipDecoder().decodeBytes(gz));
    await factory.writeDatabaseBytes(_dbName, bytes);
    await prefs.setInt(_versionKey, version);
  }
  return factory.openDatabase(_dbName);
}

/// Tests open database files directly; there are no files on the web.
Future<Database> openDatabaseFile(String path, {bool readOnly = false}) =>
    throw UnsupportedError('openDatabaseFile is not available on the web');
