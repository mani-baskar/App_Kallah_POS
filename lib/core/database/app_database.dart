import 'dart:convert';

import 'package:sqflite_common/sqlite_api.dart';

import 'database_tables.dart';

// KALLAH POS — local SQLite connection மற்றும் Version-5 schema lifecycle.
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
    this.branchUid,
    this.tenantUid,
  })  : _factory = databaseFactory,
        _path = databasePath,
        _key = databaseKey;

  final DatabaseFactory _factory;
  final String _path;
  final String _key;
  final int? deviceId;
  final String? branchUid;
  final String? tenantUid;

  static const Set<String> _localOnlyTables = {'sys_audit_events'};
  // Identity/config rows are delivered only from hosting to this device.
  // Keep them readable for PULL and local foreign keys, never outbound PUSH.
  static const Set<String> _hostOwnedTables = {'org_branches'};

  // Server-issued 32-byte per-device key; only its base64url form is held here.
  String _keyAsHex() {
    final bytes = base64Url.decode(base64Url.normalize(_key));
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
          // புதிய database: business tables + server-owned org_devices.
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
            if (oldVersion < 3 && newVersion >= 3) {
              await DatabaseTables.createSyncQueue(db);
              await DatabaseTables.refreshDirtyTriggers(db);
            }
            if (oldVersion < 4 && newVersion >= 4) {
              await DatabaseTables.createSystemDevices(db);
            }
            if (oldVersion < 5 && newVersion >= 5) {
              final columns = await db.rawQuery('PRAGMA table_info(org_devices)');
              if (!columns.any((row) => row['name'] == 'assigned_user_id')) {
                await db.execute(
                  'ALTER TABLE org_devices ADD COLUMN '
                  'assigned_user_id INTEGER REFERENCES org_users(user_id)',
                );
              }
            }
            if (newVersion > 5) {
              throw UnsupportedError(
                'No approved KALLAH migration from version '
                '$oldVersion to $newVersion',
              );
            }
          },
        ),
      );
      try {
        if (deviceId != null || branchUid != null) {
          if (deviceId == null || deviceId! <= 0 ||
              branchUid == null || branchUid!.trim().isEmpty) {
            throw StateError('Verified sync device/branch identity is incomplete');
          }
          await DatabaseTables.installSyncCaptureTriggers(
            opened,
            deviceId: deviceId!,
            branchUid: branchUid!,
          );
        }
        _db = opened;
        return opened;
      } catch (_) {
        await opened.close();
        rethrow;
      }
    } finally {
      _opening = null;
    }
  }



  // Hosting -> device only. The visible UI label is device_label; numeric
  // device_id is retained only as a stable database identity (never rendered).
  static const _rosterSettingKey = 'system.branch_roster.v1';
  static const _rosterDeviceKeys = <String>{
    'device_id', 'label', 'platform', 'status', 'assigned_user_id',
  };
  static const _rosterUserKeys = <String>{
    'user_id', 'display_name', 'role_code', 'status',
  };

  // Reads the actual normalized SQLite rows, NOT the old app_settings JSON.
  Future<Map<String, dynamic>?> readSystemRoster() async {
    final activeTenant = tenantUid, activeBranch = branchUid;
    final currentDeviceId = deviceId;
    if (activeTenant == null || activeBranch == null ||
        currentDeviceId == null || currentDeviceId <= 0) return null;
    final db = await open();
    final devices = await db.rawQuery(
      'SELECT d.device_id, d.device_label, d.platform, d.status, '
      'd.assigned_user_id, u.display_name AS assigned_user_name, '
      'ub.role_code AS assigned_role_code '
      'FROM org_devices d JOIN org_branches b ON b.branch_id=d.branch_id '
      'LEFT JOIN org_users u ON u.user_id=d.assigned_user_id '
      "AND u.tenant_uid=b.tenant_uid AND u.status='ACTIVE' "
      'AND u.deleted_at_ms IS NULL '
      'LEFT JOIN org_user_branches ub ON ub.user_id=u.user_id '
      'AND ub.branch_id=b.branch_id AND ub.deleted_at_ms IS NULL '
      'WHERE b.tenant_uid=? AND b.branch_uid=? AND b.is_active=1 '
      'ORDER BY d.device_id',
      [activeTenant, activeBranch],
    );
    if (!devices.any((d) => d['device_id'] == currentDeviceId)) return null;

    final users = await db.rawQuery(
      'SELECT u.user_id, u.display_name, u.status, ub.role_code '
      'FROM org_user_branches ub '
      'JOIN org_branches b ON b.branch_id=ub.branch_id '
      'JOIN org_users u ON u.user_id=ub.user_id '
      'WHERE b.tenant_uid=? AND b.branch_uid=? AND b.is_active=1 '
      'AND u.tenant_uid=? AND ub.deleted_at_ms IS NULL '
      'AND u.deleted_at_ms IS NULL ORDER BY u.user_id',
      [activeTenant, activeBranch, activeTenant],
    );
    return <String, dynamic>{
      'version': 2,
      'tenant_uid': activeTenant,
      'branch_uid': activeBranch,
      'devices': [
        for (final row in devices)
          <String, Object?>{
            'device_id': row['device_id'],
            'label': row['device_label'],
            'platform': row['platform'],
            'status': row['status'],
            'assigned_user_id': row['assigned_user_id'],
            'assigned_user_name': row['assigned_user_name'],
            'assigned_role_code': row['assigned_role_code'],
          },
      ],
      'users': [
        for (final row in users)
          <String, Object?>{
            'user_id': row['user_id'],
            'display_name': row['display_name'],
            'role_code': (row['role_code'] as String).toLowerCase(),
            'status': (row['status'] as String).toLowerCase(),
            'assigned_devices': [
              for (final device in devices)
                if (device['assigned_user_id'] == row['user_id'])
                  device['device_label'],
            ],
          },
      ],
    };
  }

  Future<bool> hasSystemRoster() async => (await readSystemRoster()) != null;

  // One atomic SQLite transaction updates three REAL relational tables:
  // org_devices, org_users and org_user_branches. Existing branch FK is kept.
  // The PULL/APPLYING marker stops all local business PUSH/dirty triggers.
  Future<void> applySystemRoster({
    required List<Map<String, dynamic>> devices,
    required List<Map<String, dynamic>> users,
  }) async {
    final activeTenant = tenantUid;
    final activeBranch = branchUid;
    final currentDeviceId = deviceId;
    if (activeTenant == null || activeTenant.isEmpty ||
        activeBranch == null || activeBranch.isEmpty ||
        currentDeviceId == null || currentDeviceId <= 0 ||
        devices.isEmpty || devices.length > 100 || users.length > 300) {
      throw const FormatException('Invalid activated branch roster');
    }

    final deviceIds = <int>{};
    for (final item in devices) {
      final id = item['device_id'];
      final label = item['label'];
      if (id is! int || id <= 0 || !deviceIds.add(id) ||
          label is! String || label.trim().isEmpty || label.length > 160 ||
          !const {'android', 'windows', 'web'}.contains(item['platform']) ||
          item['status'] != 'active' ||
          item.keys.any((key) => !_rosterDeviceKeys.contains(key))) {
        throw const FormatException('Invalid branch device row');
      }
    }
    if (!deviceIds.contains(currentDeviceId)) {
      throw const FormatException('Activated device missing in server roster');
    }
    final userIds = <int>{};
    for (final item in users) {
      final id = item['user_id'];
      final name = item['display_name'];
      if (id is! int || id <= 0 || !userIds.add(id) ||
          name is! String || name.trim().isEmpty || name.length > 140 ||
          !const {'owner','manager','senior_employee','employee'}
              .contains(item['role_code']) ||
          !const {'active','disabled'}.contains(item['status']) ||
          item.keys.any((key) => !_rosterUserKeys.contains(key))) {
        throw const FormatException('Invalid branch employee row');
      }
    }

    // Assignment must point to a user in the same hosted branch roster.
    for (final item in devices) {
      final assigned = item['assigned_user_id'];
      if (assigned != null && (assigned is! int || !userIds.contains(assigned))) {
        throw const FormatException('Invalid device user assignment');
      }
    }

    final db = await open();
    await db.transaction((txn) async {
      final branches = await txn.query(
        'org_branches', columns: ['branch_id'],
        where: 'tenant_uid=? AND branch_uid=? AND is_active=1',
        whereArgs: [activeTenant, activeBranch], limit: 1,
      );
      if (branches.length != 1) {
        throw StateError('Activated branch must exist before system sync');
      }
      final localBranchId = branches.single['branch_id'] as int;
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      final markerUid = (await txn.rawQuery(
        'SELECT lower(hex(randomblob(16))) AS uid',
      )).single['uid'] as String;
      await txn.insert('sync_queue', {
        'event_uid': markerUid,
        'direction': 'PULL',
        'table_name': 'org_users',
        'record_uid': activeBranch,
        'changes_json': '{}',
        'device_uid': currentDeviceId.toString(),
        'branch_uid': activeBranch,
        'created_at': now,
        'status': 'APPLYING',
      });

      // Five columns only. Device ID is a primary key / FK identity, not
      // a user-visible label. All branch IDs are trusted local FK values.
      for (final item in devices) {
        final hostedId = item['device_id'] as int;
        final existing = await txn.query(
          'org_devices', columns: ['branch_id'],
          where: 'device_id=?', whereArgs: [hostedId], limit: 1,
        );
        if (existing.isNotEmpty &&
            existing.single['branch_id'] != localBranchId) {
          throw StateError('Device ID belongs to another local branch');
        }
        final values = <String, Object?>{
          'device_label': (item['label'] as String).trim(),
          'platform': item['platform'],
          'status': item['status'],
        };
        if (existing.isEmpty) {
          await txn.insert('org_devices', {
            'device_id': hostedId,
            'branch_id': localBranchId,
            ...values,
          });
        } else {
          await txn.update('org_devices', values,
              where: 'device_id=? AND branch_id=?',
              whereArgs: [hostedId, localBranchId]);
        }
      }
      final localDevices = await txn.query('org_devices',
          columns: ['device_id'],
          where: 'branch_id=?', whereArgs: [localBranchId]);
      for (final existing in localDevices) {
        final id = existing['device_id'] as int;
        if (!deviceIds.contains(id)) {
          await txn.delete('org_devices',
              where: 'device_id=? AND branch_id=?',
              whereArgs: [id, localBranchId]);
        }
      }

      // Preserve the hosted user_id in the actual org_users table, so all
      // current and future relational FKs reference a consistent identity.
      // Fail closed instead of hijacking a pre-existing colliding local row.
      for (final item in users) {
        final hostedId = item['user_id'] as int;
        final uid = 'system:user:$activeTenant:$hostedId';
        final byId = await txn.query('org_users',
            columns: ['user_id', 'user_uid', 'tenant_uid'],
            where: 'user_id=?', whereArgs: [hostedId], limit: 1);
        final byUid = await txn.query('org_users',
            columns: ['user_id'],
            where: 'user_uid=?', whereArgs: [uid], limit: 1);
        if ((byId.isNotEmpty &&
                (byId.single['tenant_uid'] != activeTenant ||
                 byId.single['user_uid'] != uid)) ||
            (byUid.isNotEmpty && byUid.single['user_id'] != hostedId)) {
          throw StateError('Existing local user identity conflict');
        }
        final values = <String, Object?>{
          'display_name': (item['display_name'] as String).trim(),
          'status': (item['status'] as String).toUpperCase(),
          'sync_status': 'SYNCED',
          'deleted_at_ms': null,
        };
        if (byId.isEmpty) {
          await txn.insert('org_users', {
            'user_id': hostedId,
            'user_uid': uid,
            'tenant_uid': activeTenant,
            ...values,
          });
        } else {
          await txn.update('org_users', values,
              where: 'user_id=?', whereArgs: [hostedId]);
        }
        final link = await txn.query('org_user_branches',
            columns: ['user_branch_id'],
            where: 'user_id=? AND branch_id=?',
            whereArgs: [hostedId, localBranchId], limit: 1);
        final assignment = <String, Object?>{
          'role_code': (item['role_code'] as String).toUpperCase(),
          'deleted_at_ms': null,
          'sync_status': 'SYNCED',
        };
        if (link.isEmpty) {
          await txn.insert('org_user_branches', {
            'user_branch_uid': 'system:assignment:$activeBranch:$hostedId',
            'user_id': hostedId,
            'branch_id': localBranchId,
            ...assignment,
          });
        } else {
          await txn.update('org_user_branches', assignment,
              where: 'user_branch_id=?',
              whereArgs: [link.single['user_branch_id']]);
        }
      }

      // Apply device FK only AFTER hosted users and branch roles exist.
      // An omitted assignment intentionally clears old stale mapping.
      for (final item in devices) {
        await txn.update('org_devices',
            {'assigned_user_id': item['assigned_user_id']},
            where: 'device_id=? AND branch_id=?',
            whereArgs: [item['device_id'], localBranchId]);
      }

      // Removed assignments are soft-deleted, preserving historical FKs.
      // Users shared by another local branch remain untouched.
      // The hourly roster may retire server-owned assignments only.
      // Imported offline employee/staff profiles are owned by local business
      // data and must survive system catalog refresh.
      final links = await txn.rawQuery(
          'SELECT ub.user_branch_id, ub.user_id FROM org_user_branches ub '
          'JOIN org_users u ON u.user_id=ub.user_id '
          'WHERE ub.branch_id=? AND ub.deleted_at_ms IS NULL '
          'AND u.user_uid LIKE ?',
          [localBranchId, 'system:user:$activeTenant:%']);
      for (final link in links) {
        if (!userIds.contains(link['user_id'])) {
          await txn.update('org_user_branches',
              {'deleted_at_ms': now, 'sync_status': 'SYNCED'},
              where: 'user_branch_id=?',
              whereArgs: [link['user_branch_id']]);
        }
      }
      final hostedUsers = await txn.query('org_users',
          columns: ['user_id'],
          where: 'tenant_uid=? AND user_uid LIKE ? AND deleted_at_ms IS NULL',
          whereArgs: [activeTenant, 'system:user:$activeTenant:%']);
      for (final user in hostedUsers) {
        final id = user['user_id'] as int;
        if (userIds.contains(id)) continue;
        final assignedElsewhere = await txn.query('org_user_branches',
            columns: ['user_branch_id'],
            where: 'user_id=? AND deleted_at_ms IS NULL',
            whereArgs: [id], limit: 1);
        if (assignedElsewhere.isEmpty) {
          await txn.update('org_users',
              {'deleted_at_ms': now, 'status': 'DISABLED',
               'sync_status': 'SYNCED'},
              where: 'user_id=?', whereArgs: [id]);
        }
      }

      // Retire v3's incorrect JSON-only roster without hard-deleting the
      // legacy app_settings row (which has a no-hard-delete trigger).
      final oldCache = await txn.query('app_settings',
          columns: ['setting_id'],
          where: 'scope_type=? AND scope_uid=? AND setting_key=? '
                 'AND deleted_at_ms IS NULL',
          whereArgs: ['BRANCH', activeBranch, _rosterSettingKey]);
      for (final row in oldCache) {
        await txn.update('app_settings', {
          'value_json': '{}',
          'deleted_at_ms': now,
          'sync_status': 'SYNCED',
        }, where: 'setting_id=?', whereArgs: [row['setting_id']]);
      }

      // Clear only old roster metadata echoes, not business events.
      await txn.delete('sync_queue',
          where: "direction='PUSH' AND table_name='app_settings' "
                 'AND record_uid=? AND branch_uid=?',
          whereArgs: ['system:branch-roster:$activeBranch', activeBranch]);
      await txn.delete('sync_queue',
          where: 'event_uid=?', whereArgs: [markerUid]);
    });
  }

  // System catalog is display-only, always supplied by the scoped hosting API.
  // Incoming modules/features never become outgoing business PUSH events.
  Future<bool> hasSystemCatalog() async {
    final db = await open();
    final rows = await db.query('app_modules', columns: ['module_id'], limit: 1);
    return rows.isNotEmpty;
  }

  Future<List<Map<String, Object?>>> readSystemModules() async {
    final db = await open();
    return db.query('app_modules', orderBy: 'display_order ASC');
  }

  Future<List<Map<String, Object?>>> readSystemFeatures() async {
    final db = await open();
    if (branchUid == null) return const [];
    final branch = await db.query(
      'org_branches',
      columns: ['branch_id'],
      where: 'branch_uid=? AND tenant_uid=?',
      whereArgs: [branchUid, tenantUid],
      limit: 1,
    );
    if (branch.isEmpty) return const [];
    return db.query('app_features',
        where: 'branch_id=?',
        whereArgs: [branch.single['branch_id']],
        orderBy: 'feature_key ASC');
  }


  // Hourly SystemSync receives plan/limits; app operations never request them
  // online. Existing app_settings remains the single local config store.
  Future<void> applySystemPlan({
    Map<String, dynamic>? plan,
    Map<String, dynamic>? limits,
  }) async {
    if (plan == null && limits == null) return;
    final tenant = tenantUid, branch = branchUid, device = deviceId;
    if (tenant == null || branch == null || device == null || device <= 0) {
      throw StateError('Activated local plan identity missing');
    }
    if (plan != null &&
        (plan['code'] is! String || (plan['code'] as String).trim().isEmpty ||
         plan['name'] is! String || (plan['name'] as String).trim().isEmpty ||
         plan['status'] is! String || (plan['status'] as String).trim().isEmpty ||
         plan.keys.any((key) => !const {
           'code', 'name', 'status', 'valid_until',
         }.contains(key)) ||
         (plan['valid_until'] != null && plan['valid_until'] is! String))) {
      throw const FormatException('Invalid plan.current snapshot');
    }
    if (limits != null &&
        (limits.isEmpty || limits.length > 100 ||
         limits.entries.any((entry) =>
             !RegExp(r'^[a-z][a-z0-9_]{0,63}
    required List<Map<String, dynamic>> modules,
    required List<Map<String, dynamic>> features,
    required List<Map<String, dynamic>> assetModules,
  }) async {
    final activeBranch = branchUid;
    final activeTenant = tenantUid;
    if (activeBranch == null || activeTenant == null ||
        deviceId == null || deviceId! <= 0 ||
        modules.isEmpty || modules.length > 50 || features.length > 500) {
      throw StateError('Incomplete activated system catalog scope');
    }
    final moduleKeys = <String>{};
    for (final module in modules) {
      final key = module['module_key'];
      if (key is! String || key.isEmpty || key.length > 64 ||
          !RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(key) ||
          module['enabled'] is! bool || !moduleKeys.add(key)) {
        throw const FormatException('Invalid system module snapshot');
      }
    }
    final featureKeys = <String>{};
    for (final feature in features) {
      final key = feature['feature_key'];
      final parent = feature['module_key'];
      if (key is! String || key.isEmpty || key.length > 100 ||
          !RegExp(r'^[a-z][a-z0-9_.]*$').hasMatch(key) ||
          parent is! String || !moduleKeys.contains(parent) ||
          feature['enabled'] is! bool || !featureKeys.add(key)) {
        throw const FormatException('Invalid system feature snapshot');
      }
    }
    final metadata = {
      for (final asset in assetModules)
        if (asset['id'] is String) asset['id'] as String: asset,
    };
    final db = await open();
    await db.transaction((txn) async {
      final branches = await txn.query('org_branches',
          columns: ['branch_id'],
          where: 'tenant_uid=? AND branch_uid=? AND is_active=1',
          whereArgs: [activeTenant, activeBranch],
          limit: 1);
      if (branches.length != 1) {
        throw StateError('Hosting-owned branch must be provisioned first');
      }
      final branchId = branches.single['branch_id'] as int;
      final markerUid = (await txn.rawQuery(
          'SELECT lower(hex(randomblob(16))) AS uid')).single['uid'] as String;
      await txn.insert('sync_queue', {
        'event_uid': markerUid,
        'direction': 'PULL',
        'table_name': 'app_modules',
        'record_uid': activeBranch,
        'changes_json': '{}',
        'device_uid': deviceId.toString(),
        'branch_uid': activeBranch,
        'created_at': DateTime.now().toUtc().millisecondsSinceEpoch,
        'status': 'APPLYING',
      });
      final moduleIds = <String, int>{};
      for (final item in modules) {
        final key = item['module_key'] as String;
        final asset = metadata[key] ?? const <String, dynamic>{};
        final enabled = item['enabled'] == true ? 1 : 0;
        final previous = await txn.query('app_modules',
            columns: ['module_id'],
            where: 'module_key=?', whereArgs: [key], limit: 1);
        if (previous.isEmpty) {
          // The bundled JSON supplies a default for NEW SQLite rows only.
          moduleIds[key] = await txn.insert('app_modules', {
            'module_uid': 'system:module:$key',
            'module_key': key,
            'title': asset['title'] is String ? asset['title'] : key,
            'group_key': asset['group'] is String
                ? asset['group'] : 'BUSINESS MANAGEMENT',
            'icon_key': asset['icon'] is String
                ? asset['icon'] : 'widgets',
            'display_order': asset['order'] is int ? asset['order'] : 999,
            'enabled': enabled, 'sync_status': 'SYNCED',
          });
        } else {
          final id = previous.single['module_id'] as int;
          // Menu metadata stays SQLite-owned across hourly snapshots.
          await txn.update('app_modules', {
            'enabled': enabled, 'sync_status': 'SYNCED',
          }, where: 'module_id=?', whereArgs: [id]);
          moduleIds[key] = id;
        }
      }
      // Only previously server-managed modules may be disabled by absence.
      for (final previous in await txn.query('app_modules',
          columns: ['module_id', 'module_key'],
          where: "module_uid LIKE 'system:module:%'")) {
        if (!moduleKeys.contains(previous['module_key'])) {
          await txn.update('app_modules',
              const {'enabled': 0, 'sync_status': 'SYNCED'},
              where: 'module_id=?', whereArgs: [previous['module_id']]);
        }
      }
      for (final item in features) {
        final moduleId = moduleIds[item['module_key']]!;
        final code = item['feature_key'] as String;
        final values = <String, Object?>{
          'enabled': item['enabled'] == true ? 1 : 0,
          'config_json': jsonEncode({
            'reason_code': item['reason_code'] is String
                ? item['reason_code'] : '',
          }),
          'sync_status': 'SYNCED',
        };
        final previous = await txn.query('app_features',
            columns: ['feature_id'],
            where: 'module_id=? AND branch_id=? AND feature_key=?',
            whereArgs: [moduleId, branchId, code], limit: 1);
        if (previous.isEmpty) {
          await txn.insert('app_features', {
            ...values,
            'feature_uid': 'system:feature:$activeBranch:$code',
            'module_id': moduleId,
            'branch_id': branchId,
            'feature_key': code,
          });
        } else {
          await txn.update('app_features', values,
              where: 'feature_id=?',
              whereArgs: [previous.single['feature_id']]);
        }
      }
      for (final previous in await txn.query('app_features',
          columns: ['feature_id', 'feature_key'],
          where: "branch_id=? AND feature_uid LIKE 'system:feature:%'",
          whereArgs: [branchId])) {
        if (!featureKeys.contains(previous['feature_key'])) {
          await txn.update('app_features',
              const {'enabled': 0, 'sync_status': 'SYNCED'},
              where: 'feature_id=?', whereArgs: [previous['feature_id']]);
        }
      }
      // These are server-owned UI projections, never mobile-origin commands.
      await txn.delete('sync_queue',
          where: "direction='PUSH' AND branch_uid=? "
              "AND table_name IN ('app_modules','app_features')",
          whereArgs: [activeBranch]);
      await txn.delete('sync_queue',
          where: 'event_uid=?', whereArgs: [markerUid]);
    });
  }

  // Upsert the hosting-owned active branch by its stable remote UID.
  // Preserve the local branch_id primary key used by local sales/stock FKs.
  Future<void> upsertHostedBranch({
    required String hostedTenantUid,
    required String hostedBranchUid,
    required String hostedBranchCode,
    required String hostedBranchName,
    required String hostedBusinessType,
  }) async {
    if (hostedTenantUid.trim().isEmpty ||
        hostedBranchUid.trim().isEmpty ||
        hostedBranchCode.trim().isEmpty ||
        hostedBranchName.trim().isEmpty ||
        hostedBusinessType.trim().isEmpty ||
        hostedTenantUid != tenantUid ||
        hostedBranchUid != branchUid ||
        deviceId == null ||
        deviceId! <= 0) {
      throw StateError('Hosting branch identity is missing or mismatched');
    }
    final db = await open();
    await db.transaction((txn) async {
      final existing = await txn.query(
        'org_branches',
        columns: ['branch_id', 'tenant_uid'],
        where: 'branch_uid=?',
        whereArgs: [hostedBranchUid],
        limit: 1,
      );
      if (existing.isNotEmpty &&
          existing.single['tenant_uid'] != hostedTenantUid) {
        throw StateError('Existing branch belongs to another tenant');
      }

      // Existing sync triggers use this PULL/APPLYING guard. It prevents
      // hosting-originated metadata from becoming an outgoing PUSH event.
      final markerRow =
          await txn.rawQuery('SELECT lower(hex(randomblob(16))) AS uid');
      final markerUid = markerRow.single['uid'] as String;
      await txn.insert('sync_queue', {
        'event_uid': markerUid,
        'direction': 'PULL',
        'table_name': 'org_branches',
        'record_uid': hostedBranchUid,
        'changes_json': '{}',
        'device_uid': deviceId.toString(),
        'branch_uid': hostedBranchUid,
        'created_at': DateTime.now().toUtc().millisecondsSinceEpoch,
        'status': 'APPLYING',
      });
      final values = <String, Object?>{
        'tenant_uid': hostedTenantUid,
        'branch_code': hostedBranchCode,
        'name': hostedBranchName,
        'business_type': hostedBusinessType,
        'is_active': 1,
        'sync_status': 'SYNCED',
      };
      if (existing.isEmpty) {
        await txn.insert('org_branches', {
          ...values,
          'branch_uid': hostedBranchUid,
        });
      } else {
        await txn.update(
          'org_branches',
          values,
          where: 'branch_id=?',
          whereArgs: [existing.single['branch_id']],
        );
      }
      // A branch is server-authoritative: discard only that branch's
      // old accidental outgoing events, never any sales/purchase events.
      await txn.delete(
        'sync_queue',
        where: "direction='PUSH' AND table_name='org_branches' AND record_uid=?",
        whereArgs: [hostedBranchUid],
      );
      await txn.delete(
        'sync_queue',
        where: 'event_uid=?',
        whereArgs: [markerUid],
      );
    });
    await requireHostedBranch(
      hostedTenantUid: hostedTenantUid,
      hostedBranchUid: hostedBranchUid,
    );
  }

  // Offline reopen is allowed only if this exact hosted branch was
  // previously provisioned; never create an invented branch while offline.
  Future<void> requireHostedBranch({
    required String hostedTenantUid,
    required String hostedBranchUid,
  }) async {
    if (hostedTenantUid.isEmpty ||
        hostedBranchUid.isEmpty ||
        tenantUid != hostedTenantUid ||
        branchUid != hostedBranchUid) {
      throw StateError('Activated tenant/branch identity is invalid');
    }
    final db = await open();
    final rows = await db.query(
      'org_branches',
      columns: ['is_active', 'sync_status'],
      where: 'tenant_uid=? AND branch_uid=?',
      whereArgs: [hostedTenantUid, hostedBranchUid],
      limit: 1,
    );
    if (rows.length != 1 ||
        rows.single['is_active'] != 1 ||
        rows.single['sync_status'] != 'SYNCED') {
      throw StateError(
        'Hosting branch setup complete ஆகவில்லை. '
        'ஒருமுறை Internet இணைத்து setup செய்யவும்.',
      );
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
    if (_localOnlyTables.contains(table) || _hostOwnedTables.contains(table)) {
      return const <Map<String, Object?>>[];
    }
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
    if (_localOnlyTables.contains(table) || _hostOwnedTables.contains(table)) {
      throw ArgumentError.value(table, 'table', 'Table cannot be pushed to hosting');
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




  // Convert this device's local numeric foreign keys into portable parent UIDs.
  // The server MUST resolve ref_uids, never trust cross-device *_id integers.
  Future<Map<String, dynamic>> portablePushChanges(
    Map<String, Object?> queueEntry,
  ) async {
    final tableName = queueEntry['table_name'] as String;
    DatabaseTables.primaryKeyFor(tableName);
    if (_hostOwnedTables.contains(tableName)) {
      throw StateError('Hosting-owned branch cannot be pushed');
    }
    final decoded = jsonDecode(queueEntry['changes_json'] as String);
    if (decoded is! Map) {
      throw const FormatException('Invalid queued changes_json');
    }
    final changes = Map<String, dynamic>.from(decoded);
    final snapshot = changes['new'];
    if (snapshot is! Map) {
      throw const FormatException('Queued new values missing');
    }
    final values = Map<String, dynamic>.from(snapshot);
    final db = await open();
    final fks = await db.rawQuery('PRAGMA foreign_key_list($tableName)');
    final resolved = <String, String>{};
    for (final fk in fks) {
      final field = fk['from'] as String;
      final rawLocalId = values[field];
      if (rawLocalId == null) continue;
      if (rawLocalId is! int) {
        throw FormatException('Invalid foreign-key value in $tableName.$field');
      }
      final parentTable = fk['table'] as String;
      final parentPk = DatabaseTables.primaryKeyFor(parentTable);
      final parentUid = DatabaseTables.recordUidColumnFor(parentTable);
      final parents = await db.query(
        parentTable,
        columns: [parentUid],
        where: '$parentPk=?',
        whereArgs: [rawLocalId],
        limit: 1,
      );
      if (parents.isEmpty) {
        throw StateError('Missing local parent for $tableName.$field');
      }
      resolved[field] = parents.single[parentUid] as String;
    }
    return {...changes, 'ref_uids': resolved};
  }

  // 2-second worker reads only persisted outbox events. No UI / network coupling.
  Future<List<Map<String, Object?>>> pendingPush({int limit = 10}) async {
    if (limit < 1 || limit > 100) {
      throw RangeError.range(limit, 1, 100, 'limit');
    }
    final db = await open();
    return db.query(
      'sync_queue',
      where: "direction='PUSH' AND status='PENDING' AND table_name!='org_branches'",
      orderBy: 'id ASC',
      limit: limit,
    );
  }

  // ACK only after hosting says APPLIED, never merely HTTP 200/RECEIVED.
  Future<void> acknowledgePush(String eventUid) async {
    final db = await open();
    await db.transaction((txn) async {
      final entries = await txn.query(
        'sync_queue',
        where: "event_uid=? AND direction='PUSH' AND status='PENDING'",
        whereArgs: [eventUid],
        limit: 1,
      );
      if (entries.isEmpty) return;
      final event = entries.single;
      final table = event['table_name'] as String;
      final recordUid = event['record_uid'] as String;
      final uidField = DatabaseTables.recordUidColumnFor(table);
      if (_localOnlyTables.contains(table) || _hostOwnedTables.contains(table)) {
        throw StateError('Local/hosting-owned event cannot be acknowledged');
      }

      await txn.update(
        'sync_queue',
        {'status': 'SYNCED'},
        where: 'event_uid=?',
        whereArgs: [eventUid],
      );
      // A later local edit may still be pending; an old ACK must not hide it.
      final outstanding = await txn.rawQuery(
        'SELECT 1 FROM sync_queue WHERE direction=? AND table_name=? '
        "AND record_uid=? AND status!='SYNCED' LIMIT 1",
        ['PUSH', table, recordUid],
      );
      if (outstanding.isEmpty) {
        await txn.update(
          table,
          const {'sync_status': 'SYNCED'},
          where: '$uidField=? AND sync_status=?',
          whereArgs: [recordUid, 'NOT_SYNCED'],
        );
      }
    });
  }

  Future<void> markPushConflict(String eventUid) async {
    final db = await open();
    await db.update(
      'sync_queue',
      const {'status': 'CONFLICT'},
      where: "event_uid=? AND direction='PUSH' AND status='PENDING'",
      whereArgs: [eventUid],
    );
  }

  // PULL cursor is persisted inside the existing changes_json column.
  // The server must issue a monotonically increasing, branch-scoped sequence.
  Future<int> lastPulledSequence() async {
    final db = await open();
    final rows = await db.query(
      'sync_queue',
      columns: ['changes_json'],
      where: "direction='PULL' AND status='SYNCED'",
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    final data = jsonDecode(rows.first['changes_json'] as String);
    if (data is! Map || data['server_sequence'] is! int) {
      throw const FormatException('Persisted PULL sequence missing');
    }
    return data['server_sequence'] as int;
  }

  // A PULL is saved and applied in ONE transaction. The APPLYING marker
  // suppresses both dirty and PUSH-capture triggers during remote writes.
  // Local FK integers are never trusted from a different device.
  Future<bool> applyPulledEvent({
    required String eventUid,
    required String tableName,
    required String recordUid,
    required String sourceDeviceUid,
    required String sourceBranchUid,
    required int serverSequence,
    required Map<String, dynamic> changes,
  }) async {
    final uidField = DatabaseTables.recordUidColumnFor(tableName);
    if (_localOnlyTables.contains(tableName) ||
        eventUid.isEmpty ||
        recordUid.isEmpty ||
        serverSequence < 1) {
      throw ArgumentError('Invalid incoming sync event');
    }
    final scope = branchUid;
    if (scope != null && sourceBranchUid != scope) {
      throw StateError('Incoming event is outside the activated branch');
    }

    final db = await open();
    return db.transaction<bool>((txn) async {
      final previous = await txn.query(
        'sync_queue',
        columns: ['status'],
        where: 'event_uid=?',
        whereArgs: [eventUid],
        limit: 1,
      );
      if (previous.isNotEmpty) {
        return previous.first['status'] == 'SYNCED';
      }

      await txn.insert('sync_queue', {
        'event_uid': eventUid,
        'direction': 'PULL',
        'table_name': tableName,
        'record_uid': recordUid,
        'changes_json': jsonEncode({
          ...changes,
          'server_sequence': serverSequence,
        }),
        'device_uid': sourceDeviceUid,
        'branch_uid': sourceBranchUid,
        'created_at': DateTime.now().toUtc().millisecondsSinceEpoch,
        'status': 'APPLYING',
      });
      Future<bool> conflict() async {
        await txn.update(
          'sync_queue',
          const {'status': 'CONFLICT'},
          where: 'event_uid=?',
          whereArgs: [eventUid],
        );
        return false;
      }

      final pending = await txn.rawQuery(
        'SELECT 1 FROM sync_queue WHERE table_name=? AND record_uid=? '
        "AND direction='PUSH' AND status!='SYNCED' LIMIT 1",
        [tableName, recordUid],
      );
      if (pending.isNotEmpty) return conflict();

      final op = changes['op'];
      if (op != 'INSERT' && op != 'UPDATE') return conflict();
      final supplied = changes['new'];
      if (supplied is! Map) return conflict();
      final values = Map<String, dynamic>.from(supplied);
      final old = changes['old'] is Map
          ? Map<String, dynamic>.from(changes['old'] as Map)
          : <String, dynamic>{};
      if (values.containsKey(uidField) && values[uidField] != recordUid) {
        return conflict();
      }
      if (tenantUid != null &&
          values.containsKey('tenant_uid') &&
          values['tenant_uid'] != tenantUid) {
        return conflict();
      }

      final existing = await txn.query(
        tableName,
        where: '$uidField=?',
        whereArgs: [recordUid],
        limit: 1,
      );
      if (existing.isEmpty && op != 'INSERT') return conflict();

      final tableInfo = await txn.rawQuery('PRAGMA table_info($tableName)');
      final columns = {
        for (final row in tableInfo) row['name'] as String,
      };
      final fks = await txn.rawQuery('PRAGMA foreign_key_list($tableName)');
      final references = <String, String>{
        for (final fk in fks)
          fk['from'] as String: fk['table'] as String,
      };
      final refUids = changes['ref_uids'] is Map
          ? Map<String, dynamic>.from(changes['ref_uids'] as Map)
          : <String, dynamic>{};
      final writes = <String, Object?>{};

      for (final entry in values.entries) {
        final column = entry.key;
        if (!columns.contains(column) ||
            column == DatabaseTables.primaryKeyFor(tableName) ||
            const {'last_updated', 'row_version', 'sync_status'}
                .contains(column)) {
          return conflict();
        }
        if (column == uidField) continue;
        final incoming = entry.value;
        // Skip unchanged columns; their source-device FK IDs are not portable.
        if (existing.isNotEmpty && old.containsKey(column) &&
            old[column] == incoming) {
          continue;
        }
        if (references.containsKey(column) && incoming != null) {
          final foreignUid = refUids[column];
          if (foreignUid is! String || foreignUid.isEmpty) {
            return conflict();
          }
          final parentTable = references[column]!;
          final parentUidColumn =
              DatabaseTables.recordUidColumnFor(parentTable);
          final parentPk = DatabaseTables.primaryKeyFor(parentTable);
          final parent = await txn.query(
            parentTable,
            columns: [parentPk],
            where: '$parentUidColumn=?',
            whereArgs: [foreignUid],
            limit: 1,
          );
          if (parent.isEmpty) return conflict();
          writes[column] = parent.single[parentPk];
        } else if (incoming is String || incoming is num || incoming == null) {
          writes[column] = incoming;
        } else if (column.endsWith('_json') &&
            (incoming is Map || incoming is List)) {
          writes[column] = jsonEncode(incoming);
        } else {
          return conflict();
        }
      }

      if (existing.isEmpty) {
        // Imported profiles use negative local IDs on every device. A PULL
        // must not allocate a positive ID reserved for hosted system roster.
        if (tableName == 'org_users' && recordUid.startsWith('import:')) {
          final minRows = await txn.rawQuery(
              'SELECT COALESCE(MIN(user_id),0) AS minimum FROM org_users');
          final minimum = minRows.single['minimum'] as int;
          writes['user_id'] = minimum <= 0 ? minimum - 1 : -1;
        }
        await txn.insert(tableName, {
          ...writes,
          uidField: recordUid,
          'sync_status': 'SYNCED',
        });
      } else {
        await txn.update(
          tableName,
          {...writes, 'sync_status': 'SYNCED'},
          where: '$uidField=?',
          whereArgs: [recordUid],
        );
      }
      await txn.update(
        'sync_queue',
        const {'status': 'SYNCED'},
        where: 'event_uid=?',
        whereArgs: [eventUid],
      );
      return true;
    });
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
).hasMatch(entry.key) ||
             entry.value is! int || (entry.value as int) < 0))) {
      throw const FormatException('Invalid plan.import_limits snapshot');
    }
    final db = await open();
    await db.transaction((txn) async {
      final branches = await txn.query('org_branches',
          columns: ['branch_id'],
          where: 'tenant_uid=? AND branch_uid=? AND is_active=1',
          whereArgs: [tenant, branch], limit: 1);
      if (branches.length != 1) {
        throw StateError('Plan snapshot branch unavailable locally');
      }
      final markerUid = (await txn.rawQuery(
          'SELECT lower(hex(randomblob(16))) AS uid')).single['uid'] as String;
      await txn.insert('sync_queue', {
        'event_uid': markerUid,
        'direction': 'PULL',
        'table_name': 'app_settings',
        'record_uid': branch,
        'changes_json': '{}',
        'device_uid': device.toString(),
        'branch_uid': branch,
        'created_at': DateTime.now().toUtc().millisecondsSinceEpoch,
        'status': 'APPLYING',
      });
      for (final entry in <String, Map<String, dynamic>>{
        if (plan != null) 'plan.current': plan,
        if (limits != null) 'plan.import_limits': limits,
      }.entries) {
        final previous = await txn.query('app_settings',
            columns: ['setting_id'],
            where: 'scope_type=? AND scope_uid=? AND setting_key=?',
            whereArgs: ['BRANCH', branch, entry.key], limit: 1);
        final values = <String, Object?>{
          'value_json': jsonEncode(entry.value),
          'sync_status': 'SYNCED',
          'deleted_at_ms': null,
        };
        if (previous.isEmpty) {
          await txn.insert('app_settings', {
            ...values,
            'setting_uid': 'system:plan:' + branch + ':' + entry.key,
            'scope_type': 'BRANCH',
            'scope_uid': branch,
            'setting_key': entry.key,
          });
        } else {
          await txn.update('app_settings', values,
              where: 'setting_id=?', whereArgs: [previous.single['setting_id']]);
        }
      }
      // Server-originated settings must not enter ordinary business PUSH.
      await txn.delete('sync_queue',
          where: "direction='PUSH' AND table_name='app_settings' "
              'AND branch_uid=? AND record_uid IN (?, ?)',
          whereArgs: [branch,
            'system:plan:' + branch + ':plan.current',
            'system:plan:' + branch + ':plan.import_limits']);
      await txn.delete('sync_queue',
          where: 'event_uid=?', whereArgs: [markerUid]);
    });
  }

  // Read existing encrypted SQLite only. No network or JSON fallback.
  Future<Map<String, dynamic>?> readSystemPlan(String key) async {
    if (!const {'plan.current', 'plan.import_limits'}.contains(key) ||
        tenantUid == null || branchUid == null) return null;
    final db = await open();
    final rows = await db.query('app_settings',
        columns: ['value_json'],
        where: 'scope_type=? AND scope_uid=? AND setting_key=? '
            "AND sync_status='SYNCED' AND deleted_at_ms IS NULL",
        whereArgs: ['BRANCH', branchUid, key], limit: 1);
    if (rows.isEmpty) return null;
    final result = jsonDecode(rows.single['value_json'] as String);
    return result is Map ? Map<String, dynamic>.from(result) : null;
  }

  Future<void> applySystemCatalog({
    required List<Map<String, dynamic>> modules,
    required List<Map<String, dynamic>> features,
    required List<Map<String, dynamic>> assetModules,
  }) async {
    final activeBranch = branchUid;
    final activeTenant = tenantUid;
    if (activeBranch == null || activeTenant == null ||
        deviceId == null || deviceId! <= 0 ||
        modules.isEmpty || modules.length > 50 || features.length > 500) {
      throw StateError('Incomplete activated system catalog scope');
    }
    final moduleKeys = <String>{};
    for (final module in modules) {
      final key = module['module_key'];
      if (key is! String || key.isEmpty || key.length > 64 ||
          !RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(key) ||
          module['enabled'] is! bool || !moduleKeys.add(key)) {
        throw const FormatException('Invalid system module snapshot');
      }
    }
    final featureKeys = <String>{};
    for (final feature in features) {
      final key = feature['feature_key'];
      final parent = feature['module_key'];
      if (key is! String || key.isEmpty || key.length > 100 ||
          !RegExp(r'^[a-z][a-z0-9_.]*$').hasMatch(key) ||
          parent is! String || !moduleKeys.contains(parent) ||
          feature['enabled'] is! bool || !featureKeys.add(key)) {
        throw const FormatException('Invalid system feature snapshot');
      }
    }
    final metadata = {
      for (final asset in assetModules)
        if (asset['id'] is String) asset['id'] as String: asset,
    };
    final db = await open();
    await db.transaction((txn) async {
      final branches = await txn.query('org_branches',
          columns: ['branch_id'],
          where: 'tenant_uid=? AND branch_uid=? AND is_active=1',
          whereArgs: [activeTenant, activeBranch],
          limit: 1);
      if (branches.length != 1) {
        throw StateError('Hosting-owned branch must be provisioned first');
      }
      final branchId = branches.single['branch_id'] as int;
      final markerUid = (await txn.rawQuery(
          'SELECT lower(hex(randomblob(16))) AS uid')).single['uid'] as String;
      await txn.insert('sync_queue', {
        'event_uid': markerUid,
        'direction': 'PULL',
        'table_name': 'app_modules',
        'record_uid': activeBranch,
        'changes_json': '{}',
        'device_uid': deviceId.toString(),
        'branch_uid': activeBranch,
        'created_at': DateTime.now().toUtc().millisecondsSinceEpoch,
        'status': 'APPLYING',
      });
      final moduleIds = <String, int>{};
      for (final item in modules) {
        final key = item['module_key'] as String;
        final asset = metadata[key] ?? const <String, dynamic>{};
        final enabled = item['enabled'] == true ? 1 : 0;
        final previous = await txn.query('app_modules',
            columns: ['module_id'],
            where: 'module_key=?', whereArgs: [key], limit: 1);
        if (previous.isEmpty) {
          // The bundled JSON supplies a default for NEW SQLite rows only.
          moduleIds[key] = await txn.insert('app_modules', {
            'module_uid': 'system:module:$key',
            'module_key': key,
            'title': asset['title'] is String ? asset['title'] : key,
            'group_key': asset['group'] is String
                ? asset['group'] : 'BUSINESS MANAGEMENT',
            'icon_key': asset['icon'] is String
                ? asset['icon'] : 'widgets',
            'display_order': asset['order'] is int ? asset['order'] : 999,
            'enabled': enabled, 'sync_status': 'SYNCED',
          });
        } else {
          final id = previous.single['module_id'] as int;
          // Menu metadata stays SQLite-owned across hourly snapshots.
          await txn.update('app_modules', {
            'enabled': enabled, 'sync_status': 'SYNCED',
          }, where: 'module_id=?', whereArgs: [id]);
          moduleIds[key] = id;
        }
      }
      // Only previously server-managed modules may be disabled by absence.
      for (final previous in await txn.query('app_modules',
          columns: ['module_id', 'module_key'],
          where: "module_uid LIKE 'system:module:%'")) {
        if (!moduleKeys.contains(previous['module_key'])) {
          await txn.update('app_modules',
              const {'enabled': 0, 'sync_status': 'SYNCED'},
              where: 'module_id=?', whereArgs: [previous['module_id']]);
        }
      }
      for (final item in features) {
        final moduleId = moduleIds[item['module_key']]!;
        final code = item['feature_key'] as String;
        final values = <String, Object?>{
          'enabled': item['enabled'] == true ? 1 : 0,
          'config_json': jsonEncode({
            'reason_code': item['reason_code'] is String
                ? item['reason_code'] : '',
          }),
          'sync_status': 'SYNCED',
        };
        final previous = await txn.query('app_features',
            columns: ['feature_id'],
            where: 'module_id=? AND branch_id=? AND feature_key=?',
            whereArgs: [moduleId, branchId, code], limit: 1);
        if (previous.isEmpty) {
          await txn.insert('app_features', {
            ...values,
            'feature_uid': 'system:feature:$activeBranch:$code',
            'module_id': moduleId,
            'branch_id': branchId,
            'feature_key': code,
          });
        } else {
          await txn.update('app_features', values,
              where: 'feature_id=?',
              whereArgs: [previous.single['feature_id']]);
        }
      }
      for (final previous in await txn.query('app_features',
          columns: ['feature_id', 'feature_key'],
          where: "branch_id=? AND feature_uid LIKE 'system:feature:%'",
          whereArgs: [branchId])) {
        if (!featureKeys.contains(previous['feature_key'])) {
          await txn.update('app_features',
              const {'enabled': 0, 'sync_status': 'SYNCED'},
              where: 'feature_id=?', whereArgs: [previous['feature_id']]);
        }
      }
      // These are server-owned UI projections, never mobile-origin commands.
      await txn.delete('sync_queue',
          where: "direction='PUSH' AND branch_uid=? "
              "AND table_name IN ('app_modules','app_features')",
          whereArgs: [activeBranch]);
      await txn.delete('sync_queue',
          where: 'event_uid=?', whereArgs: [markerUid]);
    });
  }

  // Upsert the hosting-owned active branch by its stable remote UID.
  // Preserve the local branch_id primary key used by local sales/stock FKs.
  Future<void> upsertHostedBranch({
    required String hostedTenantUid,
    required String hostedBranchUid,
    required String hostedBranchCode,
    required String hostedBranchName,
    required String hostedBusinessType,
  }) async {
    if (hostedTenantUid.trim().isEmpty ||
        hostedBranchUid.trim().isEmpty ||
        hostedBranchCode.trim().isEmpty ||
        hostedBranchName.trim().isEmpty ||
        hostedBusinessType.trim().isEmpty ||
        hostedTenantUid != tenantUid ||
        hostedBranchUid != branchUid ||
        deviceId == null ||
        deviceId! <= 0) {
      throw StateError('Hosting branch identity is missing or mismatched');
    }
    final db = await open();
    await db.transaction((txn) async {
      final existing = await txn.query(
        'org_branches',
        columns: ['branch_id', 'tenant_uid'],
        where: 'branch_uid=?',
        whereArgs: [hostedBranchUid],
        limit: 1,
      );
      if (existing.isNotEmpty &&
          existing.single['tenant_uid'] != hostedTenantUid) {
        throw StateError('Existing branch belongs to another tenant');
      }

      // Existing sync triggers use this PULL/APPLYING guard. It prevents
      // hosting-originated metadata from becoming an outgoing PUSH event.
      final markerRow =
          await txn.rawQuery('SELECT lower(hex(randomblob(16))) AS uid');
      final markerUid = markerRow.single['uid'] as String;
      await txn.insert('sync_queue', {
        'event_uid': markerUid,
        'direction': 'PULL',
        'table_name': 'org_branches',
        'record_uid': hostedBranchUid,
        'changes_json': '{}',
        'device_uid': deviceId.toString(),
        'branch_uid': hostedBranchUid,
        'created_at': DateTime.now().toUtc().millisecondsSinceEpoch,
        'status': 'APPLYING',
      });
      final values = <String, Object?>{
        'tenant_uid': hostedTenantUid,
        'branch_code': hostedBranchCode,
        'name': hostedBranchName,
        'business_type': hostedBusinessType,
        'is_active': 1,
        'sync_status': 'SYNCED',
      };
      if (existing.isEmpty) {
        await txn.insert('org_branches', {
          ...values,
          'branch_uid': hostedBranchUid,
        });
      } else {
        await txn.update(
          'org_branches',
          values,
          where: 'branch_id=?',
          whereArgs: [existing.single['branch_id']],
        );
      }
      // A branch is server-authoritative: discard only that branch's
      // old accidental outgoing events, never any sales/purchase events.
      await txn.delete(
        'sync_queue',
        where: "direction='PUSH' AND table_name='org_branches' AND record_uid=?",
        whereArgs: [hostedBranchUid],
      );
      await txn.delete(
        'sync_queue',
        where: 'event_uid=?',
        whereArgs: [markerUid],
      );
    });
    await requireHostedBranch(
      hostedTenantUid: hostedTenantUid,
      hostedBranchUid: hostedBranchUid,
    );
  }

  // Offline reopen is allowed only if this exact hosted branch was
  // previously provisioned; never create an invented branch while offline.
  Future<void> requireHostedBranch({
    required String hostedTenantUid,
    required String hostedBranchUid,
  }) async {
    if (hostedTenantUid.isEmpty ||
        hostedBranchUid.isEmpty ||
        tenantUid != hostedTenantUid ||
        branchUid != hostedBranchUid) {
      throw StateError('Activated tenant/branch identity is invalid');
    }
    final db = await open();
    final rows = await db.query(
      'org_branches',
      columns: ['is_active', 'sync_status'],
      where: 'tenant_uid=? AND branch_uid=?',
      whereArgs: [hostedTenantUid, hostedBranchUid],
      limit: 1,
    );
    if (rows.length != 1 ||
        rows.single['is_active'] != 1 ||
        rows.single['sync_status'] != 'SYNCED') {
      throw StateError(
        'Hosting branch setup complete ஆகவில்லை. '
        'ஒருமுறை Internet இணைத்து setup செய்யவும்.',
      );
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
    if (_localOnlyTables.contains(table) || _hostOwnedTables.contains(table)) {
      return const <Map<String, Object?>>[];
    }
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
    if (_localOnlyTables.contains(table) || _hostOwnedTables.contains(table)) {
      throw ArgumentError.value(table, 'table', 'Table cannot be pushed to hosting');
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




  // Convert this device's local numeric foreign keys into portable parent UIDs.
  // The server MUST resolve ref_uids, never trust cross-device *_id integers.
  Future<Map<String, dynamic>> portablePushChanges(
    Map<String, Object?> queueEntry,
  ) async {
    final tableName = queueEntry['table_name'] as String;
    DatabaseTables.primaryKeyFor(tableName);
    if (_hostOwnedTables.contains(tableName)) {
      throw StateError('Hosting-owned branch cannot be pushed');
    }
    final decoded = jsonDecode(queueEntry['changes_json'] as String);
    if (decoded is! Map) {
      throw const FormatException('Invalid queued changes_json');
    }
    final changes = Map<String, dynamic>.from(decoded);
    final snapshot = changes['new'];
    if (snapshot is! Map) {
      throw const FormatException('Queued new values missing');
    }
    final values = Map<String, dynamic>.from(snapshot);
    final db = await open();
    final fks = await db.rawQuery('PRAGMA foreign_key_list($tableName)');
    final resolved = <String, String>{};
    for (final fk in fks) {
      final field = fk['from'] as String;
      final rawLocalId = values[field];
      if (rawLocalId == null) continue;
      if (rawLocalId is! int) {
        throw FormatException('Invalid foreign-key value in $tableName.$field');
      }
      final parentTable = fk['table'] as String;
      final parentPk = DatabaseTables.primaryKeyFor(parentTable);
      final parentUid = DatabaseTables.recordUidColumnFor(parentTable);
      final parents = await db.query(
        parentTable,
        columns: [parentUid],
        where: '$parentPk=?',
        whereArgs: [rawLocalId],
        limit: 1,
      );
      if (parents.isEmpty) {
        throw StateError('Missing local parent for $tableName.$field');
      }
      resolved[field] = parents.single[parentUid] as String;
    }
    return {...changes, 'ref_uids': resolved};
  }

  // 2-second worker reads only persisted outbox events. No UI / network coupling.
  Future<List<Map<String, Object?>>> pendingPush({int limit = 10}) async {
    if (limit < 1 || limit > 100) {
      throw RangeError.range(limit, 1, 100, 'limit');
    }
    final db = await open();
    return db.query(
      'sync_queue',
      where: "direction='PUSH' AND status='PENDING' AND table_name!='org_branches'",
      orderBy: 'id ASC',
      limit: limit,
    );
  }

  // ACK only after hosting says APPLIED, never merely HTTP 200/RECEIVED.
  Future<void> acknowledgePush(String eventUid) async {
    final db = await open();
    await db.transaction((txn) async {
      final entries = await txn.query(
        'sync_queue',
        where: "event_uid=? AND direction='PUSH' AND status='PENDING'",
        whereArgs: [eventUid],
        limit: 1,
      );
      if (entries.isEmpty) return;
      final event = entries.single;
      final table = event['table_name'] as String;
      final recordUid = event['record_uid'] as String;
      final uidField = DatabaseTables.recordUidColumnFor(table);
      if (_localOnlyTables.contains(table) || _hostOwnedTables.contains(table)) {
        throw StateError('Local/hosting-owned event cannot be acknowledged');
      }

      await txn.update(
        'sync_queue',
        {'status': 'SYNCED'},
        where: 'event_uid=?',
        whereArgs: [eventUid],
      );
      // A later local edit may still be pending; an old ACK must not hide it.
      final outstanding = await txn.rawQuery(
        'SELECT 1 FROM sync_queue WHERE direction=? AND table_name=? '
        "AND record_uid=? AND status!='SYNCED' LIMIT 1",
        ['PUSH', table, recordUid],
      );
      if (outstanding.isEmpty) {
        await txn.update(
          table,
          const {'sync_status': 'SYNCED'},
          where: '$uidField=? AND sync_status=?',
          whereArgs: [recordUid, 'NOT_SYNCED'],
        );
      }
    });
  }

  Future<void> markPushConflict(String eventUid) async {
    final db = await open();
    await db.update(
      'sync_queue',
      const {'status': 'CONFLICT'},
      where: "event_uid=? AND direction='PUSH' AND status='PENDING'",
      whereArgs: [eventUid],
    );
  }

  // PULL cursor is persisted inside the existing changes_json column.
  // The server must issue a monotonically increasing, branch-scoped sequence.
  Future<int> lastPulledSequence() async {
    final db = await open();
    final rows = await db.query(
      'sync_queue',
      columns: ['changes_json'],
      where: "direction='PULL' AND status='SYNCED'",
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    final data = jsonDecode(rows.first['changes_json'] as String);
    if (data is! Map || data['server_sequence'] is! int) {
      throw const FormatException('Persisted PULL sequence missing');
    }
    return data['server_sequence'] as int;
  }

  // A PULL is saved and applied in ONE transaction. The APPLYING marker
  // suppresses both dirty and PUSH-capture triggers during remote writes.
  // Local FK integers are never trusted from a different device.
  Future<bool> applyPulledEvent({
    required String eventUid,
    required String tableName,
    required String recordUid,
    required String sourceDeviceUid,
    required String sourceBranchUid,
    required int serverSequence,
    required Map<String, dynamic> changes,
  }) async {
    final uidField = DatabaseTables.recordUidColumnFor(tableName);
    if (_localOnlyTables.contains(tableName) ||
        eventUid.isEmpty ||
        recordUid.isEmpty ||
        serverSequence < 1) {
      throw ArgumentError('Invalid incoming sync event');
    }
    final scope = branchUid;
    if (scope != null && sourceBranchUid != scope) {
      throw StateError('Incoming event is outside the activated branch');
    }

    final db = await open();
    return db.transaction<bool>((txn) async {
      final previous = await txn.query(
        'sync_queue',
        columns: ['status'],
        where: 'event_uid=?',
        whereArgs: [eventUid],
        limit: 1,
      );
      if (previous.isNotEmpty) {
        return previous.first['status'] == 'SYNCED';
      }

      await txn.insert('sync_queue', {
        'event_uid': eventUid,
        'direction': 'PULL',
        'table_name': tableName,
        'record_uid': recordUid,
        'changes_json': jsonEncode({
          ...changes,
          'server_sequence': serverSequence,
        }),
        'device_uid': sourceDeviceUid,
        'branch_uid': sourceBranchUid,
        'created_at': DateTime.now().toUtc().millisecondsSinceEpoch,
        'status': 'APPLYING',
      });
      Future<bool> conflict() async {
        await txn.update(
          'sync_queue',
          const {'status': 'CONFLICT'},
          where: 'event_uid=?',
          whereArgs: [eventUid],
        );
        return false;
      }

      final pending = await txn.rawQuery(
        'SELECT 1 FROM sync_queue WHERE table_name=? AND record_uid=? '
        "AND direction='PUSH' AND status!='SYNCED' LIMIT 1",
        [tableName, recordUid],
      );
      if (pending.isNotEmpty) return conflict();

      final op = changes['op'];
      if (op != 'INSERT' && op != 'UPDATE') return conflict();
      final supplied = changes['new'];
      if (supplied is! Map) return conflict();
      final values = Map<String, dynamic>.from(supplied);
      final old = changes['old'] is Map
          ? Map<String, dynamic>.from(changes['old'] as Map)
          : <String, dynamic>{};
      if (values.containsKey(uidField) && values[uidField] != recordUid) {
        return conflict();
      }
      if (tenantUid != null &&
          values.containsKey('tenant_uid') &&
          values['tenant_uid'] != tenantUid) {
        return conflict();
      }

      final existing = await txn.query(
        tableName,
        where: '$uidField=?',
        whereArgs: [recordUid],
        limit: 1,
      );
      if (existing.isEmpty && op != 'INSERT') return conflict();

      final tableInfo = await txn.rawQuery('PRAGMA table_info($tableName)');
      final columns = {
        for (final row in tableInfo) row['name'] as String,
      };
      final fks = await txn.rawQuery('PRAGMA foreign_key_list($tableName)');
      final references = <String, String>{
        for (final fk in fks)
          fk['from'] as String: fk['table'] as String,
      };
      final refUids = changes['ref_uids'] is Map
          ? Map<String, dynamic>.from(changes['ref_uids'] as Map)
          : <String, dynamic>{};
      final writes = <String, Object?>{};

      for (final entry in values.entries) {
        final column = entry.key;
        if (!columns.contains(column) ||
            column == DatabaseTables.primaryKeyFor(tableName) ||
            const {'last_updated', 'row_version', 'sync_status'}
                .contains(column)) {
          return conflict();
        }
        if (column == uidField) continue;
        final incoming = entry.value;
        // Skip unchanged columns; their source-device FK IDs are not portable.
        if (existing.isNotEmpty && old.containsKey(column) &&
            old[column] == incoming) {
          continue;
        }
        if (references.containsKey(column) && incoming != null) {
          final foreignUid = refUids[column];
          if (foreignUid is! String || foreignUid.isEmpty) {
            return conflict();
          }
          final parentTable = references[column]!;
          final parentUidColumn =
              DatabaseTables.recordUidColumnFor(parentTable);
          final parentPk = DatabaseTables.primaryKeyFor(parentTable);
          final parent = await txn.query(
            parentTable,
            columns: [parentPk],
            where: '$parentUidColumn=?',
            whereArgs: [foreignUid],
            limit: 1,
          );
          if (parent.isEmpty) return conflict();
          writes[column] = parent.single[parentPk];
        } else if (incoming is String || incoming is num || incoming == null) {
          writes[column] = incoming;
        } else if (column.endsWith('_json') &&
            (incoming is Map || incoming is List)) {
          writes[column] = jsonEncode(incoming);
        } else {
          return conflict();
        }
      }

      if (existing.isEmpty) {
        // Imported profiles use negative local IDs on every device. A PULL
        // must not allocate a positive ID reserved for hosted system roster.
        if (tableName == 'org_users' && recordUid.startsWith('import:')) {
          final minRows = await txn.rawQuery(
              'SELECT COALESCE(MIN(user_id),0) AS minimum FROM org_users');
          final minimum = minRows.single['minimum'] as int;
          writes['user_id'] = minimum <= 0 ? minimum - 1 : -1;
        }
        await txn.insert(tableName, {
          ...writes,
          uidField: recordUid,
          'sync_status': 'SYNCED',
        });
      } else {
        await txn.update(
          tableName,
          {...writes, 'sync_status': 'SYNCED'},
          where: '$uidField=?',
          whereArgs: [recordUid],
        );
      }
      await txn.update(
        'sync_queue',
        const {'status': 'SYNCED'},
        where: 'event_uid=?',
        whereArgs: [eventUid],
      );
      return true;
    });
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
