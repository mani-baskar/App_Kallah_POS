import 'dart:convert';

import 'package:sqflite_common/sqlite_api.dart';

import 'database_tables.dart';

// KALLAH POS — local SQLite connection மற்றும் Version-2 schema lifecycle.
//
// முக்கியமான பிரிவுகள்:
//   database_tables.dart -> CREATE TABLE/INDEX/VIEW/TRIGGER definitions
//   app_database.dart     -> ஒரே connection, version, transactions, pending sync
//   app_data_provider.dart -> எதிர்கால UI ↔ SQLite bridge (இப்போது JSON மட்டும்)
//
// Android/Windows: main.dart-ல் sqflite_ffi factory register செய்யப்படுகிறது.
// app.dart ApplicationSupportDirectory path மற்றும் activation-ல் கிடைக்கும்
// per-device key-ஐ இங்கே inject செய்கிறது. SQLCipher build pubspec hooks-ல் தேர்வு.
class AppDatabase {
  AppDatabase({
    required DatabaseFactory databaseFactory,
    required String databasePath,
    required String databaseKey,
    this.deviceId,
  })  : _factory = databaseFactory,
        _path = databasePath,
        _databaseKey = databaseKey;

  final DatabaseFactory _factory;
  final String _path;
  final String _databaseKey;
  final int? deviceId;

  static const Set<String> _localOnlyTables = {'sys_audit_events'};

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
            await db.execute("PRAGMA key = \"x'$keyHex'\"");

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
          // Version 1 -> 2: existing audit rows பாதுகாக்கப்படும்.
          // புதிய column nullable; பழைய event-களுக்கு device_id இல்லை.
          onUpgrade: (db, oldVersion, newVersion) async {
            if (oldVersion < 2 && newVersion >= 2) {
              await db.execute(
                'ALTER TABLE sys_audit_events ADD COLUMN device_id INTEGER',
              );
              await db.execute(
                'CREATE INDEX IF NOT EXISTS idx_audit_device_date '
                'ON sys_audit_events(device_id,event_at_ms DESC)',
              );
            }
            if (newVersion > 2) {
              throw UnsupportedError(
                'No approved KALLAH migration from version '
                '$oldVersion to $newVersion',
              );
            }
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
    if (_localOnlyTables.contains(table)) return const <Map<String, Object?>>[];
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
    if (_localOnlyTables.contains(table)) {
      throw ArgumentError.value(table, 'table', 'Local-only table cannot be synced');
    }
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


  // Local-only audit event. The verified hosting Device ID identifies the writer.
  // sys_audit_events is deliberately excluded from all outbound sync reads.
  Future<int> recordAuditEvent({
    required String auditUid,
    required String entityType,
    required String entityUid,
    required String action,
    int? branchId,
    int? actorUserId,
    int? eventAtMs,
    Map<String, Object?>? details,
  }) async {
    final currentDeviceId = deviceId;
    if (currentDeviceId == null || currentDeviceId <= 0) {
      throw StateError('A verified hosting Device ID is required for local audit');
    }
    if (auditUid.trim().isEmpty ||
        entityType.trim().isEmpty ||
        entityUid.trim().isEmpty ||
        action.trim().isEmpty) {
      throw ArgumentError('Audit UID, entity type, entity UID and action are required');
    }

    final db = await open();
    return db.insert('sys_audit_events', {
      'audit_uid': auditUid,
      'branch_id': branchId,
      'actor_user_id': actorUserId,
      'device_id': currentDeviceId,
      'entity_type': entityType,
      'entity_uid': entityUid,
      'action': action,
      'event_at_ms':
          eventAtMs ?? DateTime.now().toUtc().millisecondsSinceEpoch,
      'details_json': details == null ? null : jsonEncode(details),
      'sync_status': 'SYNCED',
    });
  }

  Future<void> close() async {
    final pending = _opening;
    if (pending != null) await pending;
    final current = _db;
    _db = null;
    if (current != null && current.isOpen) await current.close();
  }
}
