import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as mobile_sqlite;
import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as windows_sqlite;

import 'Default%20Data%20Injecting.dart';
import 'database_tables.dart';

// ஒரே SQLite connection: Debug Viewer மற்றும் JSON Import இரண்டும் இதையே reuse செய்யும்.
// Mobile மற்றும் Windows-ல் database அந்தந்த device app-data folder-ல் இருக்கும்.
class AppDatabase {
  AppDatabase._();

  static Database? _connection;
  static Future<Database>? _opening;

  static Future<Database> open() {
    if (_connection?.isOpen == true) {
      return Future<Database>.value(_connection!);
    }
    return _opening ??= _openForPlatform();
  }

  static Future<Database> _openForPlatform() async {
    try {
      if (kIsWeb) {
        throw UnsupportedError('இந்த test-ல் Android / Windows மட்டும்.');
      }

      final DatabaseFactory factory;
      if (Platform.isAndroid) {
        factory = mobile_sqlite.databaseFactory;
      } else if (Platform.isWindows) {
        windows_sqlite.sqfliteFfiInit();
        factory = windows_sqlite.databaseFactoryFfi;
      } else {
        throw UnsupportedError('இந்த test-ல் Android / Windows மட்டும்.');
      }

      // Source directory அல்ல; platform வழங்கும் private app-data directory.
      final directory = await getApplicationSupportDirectory();
      await directory.create(recursive: true);
      final dbPath = path.join(directory.path, 'kallah.db');

      final db = await factory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 1,
          onConfigure: (db) async {
            await db.execute('PRAGMA foreign_keys = ON');
          },
          onCreate: (db, version) async {
            // முதல் install-ல் 3 tables + modules default rows மட்டும்.
            // categories / products JSON இங்கே import ஆகாது.
            await createKallahTestTables(db);
            await insertDefaultTestModules(db);
          },
        ),
      );
      _connection = db;
      return db;
    } finally {
      // Open தோல்வியடைந்தாலும் அடுத்த முயற்சியில் retry செய்யலாம்.
      _opening = null;
    }
  }

  static Future<void> close() async {
    final db = _connection;
    _connection = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}
