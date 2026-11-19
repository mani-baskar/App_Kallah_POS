import 'dart:convert';

import 'package:sqflite_common/sqlite_api.dart';

import 'database_tables.dart';

// KALLAH POS — local SQLite connection மற்றும் Version-1 schema lifecycle.
//
// முக்கியமான பிரிவுகள்:
//   database_tables.dart -> CREATE TABLE/INDEX/VIEW/TRIGGER definitions
//   app_database.dart     -> ஒரே connection, version, transactions, pending sync
//   app_data_provider.dart -> எதிர்கால UI ↔ SQLite bridge (இப்போது JSON மட்டும்)
//
// Android/Windows: SQLite database factory மற்றும் அந்த platform-ன்
// ApplicationSupportDirectory-ல் இருக்கும் முழு database path ஆகியவற்றை
// app startup-ல் inject செய்ய வேண்டும். இந்த இரண்டு dependencies-உம்
// இன்னும் wire செய்யப்படவில்லை; இங்கே platform/plugin-ஐ guess செய்யவில்லை.
// இப்போது SQLite schema definition மட்டும்; API/cloud sync implement இல்லை.
class AppDatabase {
  AppDatabase({
    required DatabaseFactory databaseFactory,
    required String databasePath,
    required String databaseKey,
  })  : _factory = databaseFactory,
        _path = databasePath,
        _databaseKey = databaseKey;

  final DatabaseFactory _factory;
  final String _path;
  final String _databaseKey;

  // Server-issued 32-byte per-device key; only its base64url form is held here.
  String _keyAsHex() {
    final bytes = base64Url.decode(base64Url.normalize(_databaseKey));
    if (bytes.length != 32) {
      throw ArgumentError('SQLCipher key must contain exactly 32 bytes');
    }
    return bytes
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  Database? _db;
  Future<Database>? _opening;

  // ஒரே time-ல் பல screens query கேட்டாலும் connection-ஐ ஒருமுறை open செய்.
  Future<Database> open() {
    final existing = _db;
    if (existing != null && existing.isOpen) return Future.value(existing);
    return _opening ??= _openNew();
  }

  Future<Database> _openNew() async {
    try {
      final opened = await _factory.openDatabase(
        _path,
        options: OpenDatabaseOptions(
          version: DatabaseTables.version,
          // ஒவ்வொரு connection-க்கும் FK enforcement கட்டாயம்.
          onConfigure: (db) async {
            // Key must be applied before the first schema/page read.
            final keyHex = _keyAsHex();
            await db.execute('PRAGMA key = "x' + String.fromCharCode(39) + keyHex + String.fromCharCode(39) + '"');

            // Fail closed if the build accidentally loads plain SQLite.
            final cipher = await db.rawQuery('PRAGMA cipher_version');
            if (cipher.isEmpty || cipher.first.values.first is! String) {
              throw UnsupportedError('SQLCipher native library is not loaded');
            }
            // Existing encrypted files with a wrong key must never be treated as new databases.
            await db.rawQuery('SELECT count(*) FROM sqlite_master');
            await db.execute('PRAGMA foreign_keys = ON');
          },
          // புதிய database: 25 tables, constraints, indexes, triggers, views.
          onCreate: (db, version) async {
            await DatabaseTables.create(db);
          },
          // தற்போதைய schema version=1. Future v2 migrations முதலில்
          // user approval + explicit migration script பெற்ற பிறகே சேர்க்க வேண்டும்.
          onUpgrade: (db, oldVersion, newVersion) async {
            throw UnsupportedError(
              'No approved KALLAH migration from version '
              '$oldVersion to $newVersion',
            );
          },
        ),
      );
      _db = opened;
      return opened;
    } finally {
      _opening = null;
    }
  }

  // Sale + lines + payment + stock movement அனைத்தும் ஒரே atomic transaction
  // ஆக future feature implementation-ல் எழுத வேண்டும்.
  Future<T> transaction<T>(
    Future<T> Function(Transaction txn) action,
  ) async {
    final db = await open();
    return db.transaction<T>(action);
  }

  // Sync worker எதிர்காலத்தில் ஒவ்வொரு table-லிருந்தும் pending rows-ஐ
  // pagination-ஆக எடுக்க இந்த method-ஐ பயன்படுத்தலாம்.
  // deleted_at_ms உள்ள tombstone rows-உம் sync ஆக வேண்டுமென்பதால் filter இல்லை.
  // Last-synced watermark மட்டும் வைத்து skip செய்யாதே; clock drift இருக்கலாம்.
  Future<List<Map<String, Object?>>> readNotSynced(
    String table, {
    int limit = 100,
  }) async {
    DatabaseTables.primaryKeyFor(table); // SQL identifier whitelist
    if (limit < 1 || limit > 1000) {
      throw RangeError.range(limit, 1, 1000, 'limit');
    }
    final db = await open();
    return db.query(
      table,
      where: 'sync_status = ?',
      whereArgs: const ['NOT_SYNCED'],
      orderBy: 'last_updated ASC',
      limit: limit,
    );
  }

  // Server successful acknowledgement கிடைத்த பிறகு மட்டுமே இதை call செய்.
  // Sync நடந்துகொண்டிருக்கும்போது local record change ஆனால் row_version
  // உயரும். Old ack அந்த new change-ஐ SYNCED என்று தவறாக mark செய்யாது.
  //
  // Example:
  //   final rows = await readNotSynced('pos_sales');
  //   // SEND rows; SERVER ACK (not implemented in this repository).
  //   await markSyncedAfterAck(
  //     'pos_sales',
  //     localId: row['sale_id'] as int,
  //     expectedRowVersion: row['row_version'] as int,
  //   );
  Future<bool> markSyncedAfterAck(
    String table, {
    required int localId,
    required int expectedRowVersion,
  }) async {
    final pk = DatabaseTables.primaryKeyFor(table); // safe known identifier
    if (localId <= 0 || expectedRowVersion < 1) {
      throw ArgumentError('Invalid local ID / expected row version');
    }
    final db = await open();
    final affected = await db.update(
      table,
      const {'sync_status': 'SYNCED'},
      where: '$pk = ? AND row_version = ? AND sync_status = ?',
      whereArgs: [localId, expectedRowVersion, 'NOT_SYNCED'],
    );
    return affected == 1;
    // Only sync_status changes: business-update trigger does not fire.
    // last_updated/row_version are not altered by acknowledgement.
  }

  Future<void> close() async {
    final pending = _opening;
    if (pending != null) await pending;
    final current = _db;
    _db = null;
    if (current != null && current.isOpen) await current.close();
  }
}
