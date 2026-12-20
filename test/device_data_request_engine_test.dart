import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:app_kallah_pos/activation/secure_device_store.dart';
import 'package:app_kallah_pos/core/common/device_data_access/device_data_access_policy.dart';
import 'package:app_kallah_pos/core/common/device_data_access/device_data_request_engine.dart';
import 'package:app_kallah_pos/core/common/image_process/media_backup_bundle.dart';
import 'package:app_kallah_pos/core/common/sync/business_transaction/business_transaction_engine.dart';
import 'package:app_kallah_pos/core/common/sync/infrastructure/infrastructure_engine.dart';
import 'package:app_kallah_pos/core/common/sync/sync_policy.dart';
import 'package:app_kallah_pos/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Inbox implements DeviceCommandChannel {
  @override
  final installation = 'install-A';
  Map<String, Object?>? pending, result;
  bool granted = true;
  @override
  Future<Map<String, Object?>?> claim(ActivationSession session) async {
    final once = pending;
    pending = null;
    return once;
  }

  @override
  Future<bool> authorized(
    ActivationSession session,
    Map<String, Object?> claim,
  ) async => granted;
  @override
  Future<void> submit(
    ActivationSession session,
    Map<String, Object?> result,
  ) async => this.result = result;

  int attempts = 0;
  Uint8List? interrupted;
  final Map<String, List<int>> uploadedBlobs = {};

  @override
  Future<Map<String, Object?>> requestSnapshotUploadUrls(
    ActivationSession session,
    String commandUid,
    Map<String, Object?> payload,
  ) async => {
    'bucket': 'kallah-dev',
    'folder_prefix': 'tenants/T-B/device-db-snapshots/2026-12/test_DEV-41',
    'db_r2_key': 'tenants/T-B/device-db-snapshots/2026-12/test_DEV-41/device_41.db',
    'db_upload_url': 'https://r2.test/put/db',
    'backup_r2_key': 'tenants/T-B/device-db-snapshots/2026-12/test_DEV-41/device_41.kallahbackup',
    'backup_upload_url': 'https://r2.test/put/backup',
    'content_type': 'application/octet-stream',
  };

  @override
  Future<void> uploadBytesToPresignedUrl(
    String uploadUrl,
    Uint8List bytes,
    String contentType,
  ) async {
    attempts++;
    if (uploadUrl.endsWith('/backup')) {
      if (interrupted == null) {
        interrupted = bytes;
        throw const SocketException('connection reset');
      }
      expect(bytes, same(interrupted));
    }
    uploadedBlobs[uploadUrl] = List<int>.from(bytes);
  }
}

class _R2Offline extends HttpDeviceCommandChannel {
  _R2Offline(http.Client client) : super(
    transport: BackendTransport(client: client),
    proof: (_, _, _) async => {'X-Proof': 'fixture'},
    installation: 'install-A',
    verifyEnvelope: (data) async => data,
    checkGrant: (_, _) async => true,
  );

  int puts = 0;
  Uint8List? first;

  @override
  Future<void> uploadBytesToPresignedUrl(String url, Uint8List bytes, String type) async {
    puts++;
    first ??= bytes;
    expect(bytes, same(first));
    throw const SocketException('R2 offline');
  }
}

void main() {
  test('Signed JSON backup accepts a delayed receipt without replay', () async {
    final session = ActivationSession(
      username: 'owner', licenseKey: 'fixture', deviceKey: 'fixture',
      databaseKey: 'fixture', expiresAt: DateTime.now().add(const Duration(days: 1)),
      tenantUid: 'T', branchUid: 'B', deviceUid: '41', accessToken: 'fixture',
    );
    var sent = 0;
    Object? offset;
    final channel = HttpDeviceCommandChannel(
      transport: BackendTransport(client: MockClient((request) async {
        sent++;
        offset = jsonDecode(request.body)['offset'];
        await Future<void>.delayed(const Duration(seconds: 18));
        return http.Response(jsonEncode({'success': true, 'data': {
          'backup_r2_key': 'scoped-key', 'sha256': 'hash', 'size_bytes': 3,
        }}), 200);
      })),
      proof: (_, _, _) async => {'X-Proof': 'fixture'},
      installation: 'inst', verifyEnvelope: (data) async => data, checkGrant: (_, _) async => true,
    );
    final result = channel.relayBackup(session, 'test-id', 'req',
        Uint8List.fromList([1, 2, 3]), 'hash', 'scoped-key', partBytes: 524288);
    await result;
    expect(offset, 0);
    expect(sent, 1);
  });

  test('Backup relay pins origin, exact bytes, command path and receipt', () async {
    final session = ActivationSession(
      username: 'owner', licenseKey: 'fixture', deviceKey: 'fixture',
      databaseKey: 'fixture', expiresAt: DateTime.now().add(const Duration(days: 1)),
      tenantUid: 'T', branchUid: 'B', deviceUid: '41', accessToken: 'fixture',
    );
    final blob = Uint8List.fromList([0, 255, 2]);
    final channel = HttpDeviceCommandChannel(
      transport: BackendTransport(client: MockClient((request) async {
        expect(request.url.host, 'api.kallah.in');
        expect(request.url.path, endsWith('/devices/commands/test-id/snapshot-backup'));
        expect(request.followRedirects, isFalse);
        expect(request.bodyBytes, blob);
        expect(request.headers['x-snapshot-installation'], 'inst');
        expect(request.headers['x-snapshot-request'], 'req');
        return http.Response(jsonEncode({'success': true, 'data': {
          'backup_r2_key': 'scoped-key', 'sha256': 'hash', 'size_bytes': 3,
        }}), 200);
      })),
      proof: (_, _, bytes) async {
        expect(bytes, blob);
        return {'X-Proof': 'fixture'};
      },
      installation: 'inst', verifyEnvelope: (data) async => data, checkGrant: (_, _) async => true,
    );
    await channel.relayBackup(session, 'test-id', 'req', blob, 'hash', 'scoped-key');
    await expectLater(channel.relayBackup(session, 'test-id', 'req', blob, 'hash', 'wrong'),
        throwsFormatException);
  });

  test('Scoped device diagnostic is read-only and rejects expired or unapproved commands', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    sqfliteFfiInit();
    final key = base64UrlEncode(List.filled(32, 31));
    final database = AppDatabase(
      databaseFactory: databaseFactoryFfiNoIsolate,
      databasePath: inMemoryDatabasePath,
      databaseKey: key,
      tenantUid: 'T',
      branchUid: 'B',
      deviceId: 41,
    );
    addTearDown(database.close);
    await database.upsertHostedBranch(
      hostedTenantUid: 'T',
      hostedBranchUid: 'B',
      hostedBranchCode: 'B',
      hostedBranchName: 'Branch',
      hostedBusinessType: 'retail',
    );
    await database.applySystemRoster(
      devices: [
        {
          'device_id': 41,
          'label': 'Terminal',
          'platform': 'windows',
          'status': 'active',
          'assigned_user_id': 1,
        },
      ],
      users: [
        {
          'user_id': 1,
          'display_name': 'Owner',
          'role_code': 'owner',
          'status': 'active',
        },
      ],
    );
    await database.applySystemRoster(
      devices: [
        {
          'device_id': 41,
          'label': 'Terminal',
          'platform': 'windows',
          'status': 'active',
          'assigned_user_id': 1,
        },
      ],
      users: [
        {
          'user_id': 1,
          'display_name': 'Owner',
          'role_code': 'owner',
          'status': 'active',
        },
      ],
    );
    final db = await database.open();
    final session = ActivationSession(
      username: 'owner',
      licenseKey: 'fixture',
      deviceKey: 'fixture',
      databaseKey: key,
      expiresAt: DateTime.now().add(const Duration(days: 1)),
      tenantUid: 'T',
      branchUid: 'B',
      deviceUid: '41',
      accessToken: 'fixture',
    );
    final inbox = _Inbox();
    final engine = DeviceDataRequestEngine(
      database,
      () async => session,
      channel: inbox,
    );
    final now = DateTime.now().millisecondsSinceEpoch;
    final command = <String, Object?>{
      'request_uid': 'request',
      'command_uid': 'command',
      'installation_uid': 'install-A',
      'tenant_uid': 'T',
      'branch_uid': 'B',
      'device_uid': '41',
      'query_id': DeviceDataAccessPolicy.query,
      'query_version': 1,
      'requester': 'authorized-owner',
      'purpose': DeviceDataAccessPolicy.purpose,
      'permission': DeviceDataAccessPolicy.permission,
      'parameters': {},
      'policy_revision': 'rev1',
      'created_ms': now - 1000,
      'expires_ms': now + 60000,
    };
    final before = await db.rawQuery('SELECT total_changes() AS writes');
    inbox.pending = command;
    await engine.check(() => true);
    expect(inbox.result?['status'], 'COMPLETED');
    expect(inbox.result?['rows'], [
      {'pending_count': 0},
    ]);
    expect(await db.rawQuery('SELECT total_changes() AS writes'), before);
    inbox.pending = command;
    await engine.check(() => true);
    expect(inbox.result?['status'], 'REJECTED');
    for (final change in [
      {'sql': 'SELECT * FROM org_users'},
      {'query_id': 'unregistered'},
      {
        'parameters': {'branch_uid': 'other'},
      },
      {'expires_ms': now - 1},
    ]) {
      inbox.pending = {...command, ...change};
      await engine.check(() => true);
      expect(inbox.result?['status'], 'REJECTED');
      expect(inbox.result?.containsKey('rows'), isFalse);
    }
    inbox.result = null;
    inbox.pending = {...command, 'installation_uid': 'other'};
    await expectLater(engine.check(() => true), throwsFormatException);
    expect(inbox.result, isNull);
    inbox.pending = command;
    inbox.granted = false;
    await engine.check(() => true);
    expect(inbox.result?['status'], 'REJECTED');
    expect(await db.rawQuery('SELECT total_changes() AS writes'), before);

    // Additional allowlisted read-only queries: replica_status & audit_summary.
    inbox.granted = true;
    inbox.pending = {
      ...command,
      'request_uid': 'req-replica',
      'command_uid': 'cmd-replica',
      'query_id': DeviceDataAccessPolicy.replicaStatusQuery,
      'permission': 'device.diagnostics.sync.read',
      'purpose': 'sync_diagnostics',
      'parameters': {},
    };
    await engine.check(() => true);
    expect(inbox.result?['status'], 'COMPLETED');
    expect((inbox.result?['rows'] as List).first, containsPair('pending_commands', 0));
    expect(await db.rawQuery('SELECT total_changes() AS writes'), before);

    inbox.pending = {
      ...command,
      'request_uid': 'req-audit',
      'command_uid': 'cmd-audit',
      'query_id': DeviceDataAccessPolicy.auditSummaryQuery,
      'permission': 'device.diagnostics.audit.read',
      'purpose': 'audit_diagnostics',
      'parameters': {'since_ms': 0},
    };
    await engine.check(() => true);
    expect(inbox.result?['status'], 'COMPLETED');
    expect(inbox.result?['rows'], isA<List>());
    expect(await db.rawQuery('SELECT total_changes() AS writes'), before);
  });

  test('Pinned Ed25519 write lease verifies Python-signed token and enables customer pilot commit', () async {
    sqfliteFfiInit();
    final key = base64UrlEncode(List.filled(32, 41));
    final database = AppDatabase(
      databaseFactory: databaseFactoryFfiNoIsolate,
      databasePath: inMemoryDatabasePath,
      databaseKey: key,
      tenantUid: 'T',
      branchUid: 'B',
      deviceId: 41,
    );
    addTearDown(database.close);
    await database.upsertHostedBranch(
      hostedTenantUid: 'T',
      hostedBranchUid: 'B',
      hostedBranchCode: 'B',
      hostedBranchName: 'Branch',
      hostedBusinessType: 'retail',
    );
    await database.applySystemRoster(
      devices: [
        {
          'device_id': 41,
          'label': 'Terminal',
          'platform': 'windows',
          'status': 'active',
          'assigned_user_id': 1,
        },
      ],
      users: [
        {
          'user_id': 1,
          'display_name': 'Owner',
          'role_code': 'owner',
          'status': 'active',
        },
      ],
    );
    final db = await database.open();
    final branchId = (await db.query('org_branches', columns: ['branch_id'])).single['branch_id'] as int;
    await db.insert('app_modules', {
      'module_uid': 'mod-cust',
      'module_key': 'customers',
      'title': 'Customers',
      'group_key': 'PEOPLE & PARTNERS',
      'icon_key': 'groups',
      'enabled': 1,
      'sync_status': 'SYNCED',
    });
    final modId = (await db.query('app_modules', columns: ['module_id'])).single['module_id'] as int;
    await db.insert('app_features', {
      'feature_uid': 'feat-cust-manage',
      'module_id': modId,
      'branch_id': branchId,
      'feature_key': 'customer.manage',
      'enabled': 1,
      'sync_status': 'SYNCED',
    });

    // Vector signed by Python app.core.device_crypto.sign_write_lease with key='17'*32.
    const pubHex = '31debe55d37c722768b137131caa6087080b2e0b60b94bd785d14575cfa498bc';
    const token =
        'write1.eyJhY3Rvcl91aWQiOiIxIiwiYnJhbmNoX3VpZCI6IkIiLCJkZXZpY2VfdWlkIjoiNDEiLCJleHBpcmVzX21zIjo0MTAyNDQ0ODAwMDAwLCJmdW5jdGlvbnMiOlsiY3VzdG9tZXIubWFuYWdlIl0sImluc3RhbGxhdGlvbl91aWQiOiJpbnN0YWxsLUEiLCJpc3N1ZWRfbXMiOjE3MDAwMDAwMDAwMDAsImtleV9pZCI6ImVkMjU1MTk6ZTM3YWJjZDc5ZWZkMDhkYiIsInBvbGljeV9yZXZpc2lvbiI6InJldjEiLCJwdXJwb3NlIjoiYnVzaW5lc3Nfd3JpdGUiLCJzZXJ2ZXJfdGltZV9tcyI6MTcwMDAwMDAwMDAwMCwidGVuYW50X3VpZCI6IlQiLCJ2IjoxfQ.IsWfZdlRksfl7ddjiEhpfpVRMJQlWdSwmyVO6uWLZYcaqnGZCG_vLAJEk0kxRziBQX7SM1vh218VBWpG6scQCg';

    final verifier = SignedEnvelopeVerifier(publicKeyHex: pubHex);
    final authority = WriteLeaseAuthority.pinned(
      installation: 'install-A',
      verifier: verifier,
    );
    final lease = await authority.validate(token, 'T', 'B', '41');
    expect(lease.actor, '1');
    expect(lease.functions, contains('customer.manage'));
    await db.transaction((txn) => authority.cache(txn, branchId, token, lease));

    final transport = BackendTransport();
    addTearDown(transport.close);
    final replica = HttpBusinessReplica.customerPilot(
      transport: transport,
      installation: 'install-A',
      initialEpoch: 'epoch-1',
      verifier: verifier,
    );
    final engine = BusinessTransactionEngine(
      database,
      () async => ActivationSession(
        username: 'owner',
        licenseKey: 'k',
        deviceKey: 'd',
        databaseKey: key,
        expiresAt: DateTime.now().add(const Duration(days: 1)),
        tenantUid: 'T',
        branchUid: 'B',
        deviceUid: '41',
        accessToken: 'tok',
      ),
      replica: replica,
      writeLeases: authority,
    );

    final cmd = CustomerUpsertCommand(
      operation: 'op-cust-1',
      aggregate: 'cust-uid-1',
      installation: 'install-A',
      actor: '1',
      policyRevision: 'rev1',
      tenantUid: 'T',
      deviceId: 41,
      baseRevision: 0,
      customerCode: 'C001',
      customerName: 'Asha Traders',
      phoneE164: '+919876543210',
    );
    await engine.commit(cmd);

    final party = (await db.query('mst_parties', where: 'party_uid=?', whereArgs: ['cust-uid-1'])).single;
    expect(party['party_name'], 'Asha Traders');
    final queued = (await db.query('syn_replica_commands', where: 'record_uid=?', whereArgs: ['op-cust-1'])).single;
    expect(queued['state'], 'PENDING');
    expect(queued['request_hash'], cmd.sha256);

    // Tampered token fails closed.
    final tampered = '${token.substring(0, token.length - 2)}AA';
    await expectLater(
      authority.validate(tampered, 'T', 'B', '41'),
      throwsStateError,
    );
  });

  test('Platform-Admin-signed remote SQLite repair executes atomically, rolls back on error, and rejects unsafe SQL', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final key = base64Encode(List<int>.filled(32, 7));
    final dir = await Directory.systemTemp.createTemp('kallah_repair_test_');
    addTearDown(() => dir.delete(recursive: true));
    final database = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: '${dir.path}/repair.db',
      databaseKey: key,
      tenantUid: 'T',
      branchUid: 'B',
      deviceId: 41,
      userId: 1,
    );
    addTearDown(database.close);
    await database.upsertHostedBranch(
      hostedTenantUid: 'T',
      hostedBranchUid: 'B',
      hostedBranchCode: 'B',
      hostedBranchName: 'Main',
      hostedBusinessType: 'retail',
    );
    await database.applySystemRoster(
      devices: [
        {
          'device_id': 41,
          'label': 'Counter 1',
          'platform': 'windows',
          'status': 'active',
          'assigned_user_id': 1,
        },
      ],
      users: [
        {
          'user_id': 1,
          'display_name': 'Owner',
          'role_code': 'owner',
          'status': 'active',
        },
      ],
    );
    final db = await database.open();
    await db.insert('app_settings', {
      'setting_uid': 'repair-test-uid-1',
      'scope_type': 'BRANCH',
      'scope_uid': 'B',
      'setting_key': 'repair.test.key',
      'value_json': '"before"',
    });
    await db.insert('syn_replica_checkpoints', {
      'branch_id': 1,
      'record_uid': 'cp-general-1',
      'installation_uid': 'install-A',
      'stream_key': 'general',
      'filter_version': 1,
      'epoch': 'e1',
      'applied_seq': 50,
      'confirmed_ms': 1000,
      'modified_at_ms': 1000,
    });

    final session = ActivationSession(
      username: 'owner',
      licenseKey: 'fixture',
      deviceKey: 'fixture',
      databaseKey: key,
      expiresAt: DateTime.now().add(const Duration(days: 1)),
      tenantUid: 'T',
      branchUid: 'B',
      deviceUid: '41',
      accessToken: 'fixture',
    );
    final inbox = _Inbox();
    var repairCallbacks = 0;
    final engine = DeviceDataRequestEngine(
      database,
      () async => session,
      channel: inbox,
      onRepairCommitted: () async {
        repairCallbacks++;
      },
    );
    final now = DateTime.now().millisecondsSinceEpoch;
    Map<String, Object?> repairCmd(
      String id,
      Map<String, Object?> params,
    ) => {
      'request_uid': 'req-$id',
      'command_uid': 'cmd-$id',
      'installation_uid': 'install-A',
      'tenant_uid': 'T',
      'branch_uid': 'B',
      'device_uid': '41',
      'query_id': DeviceDataAccessPolicy.sqliteRepairQuery,
      'query_version': 1,
      'requester': 'platform_admin_1',
      'purpose': 'platform_sqlite_repair',
      'permission': 'platform.device.sqlite.repair',
      'parameters': params,
      'policy_revision': 'platform_admin_repair_v1',
      'created_ms': now - 1000,
      'expires_ms': now + 3600 * 1000,
    };

    // 1. Unsafe DDL / PRAGMA / multi-statement rejected before touching SQLite.
    for (final bad in [
      'DROP TABLE app_settings',
      'PRAGMA user_version = 1',
      'SELECT 1; DELETE FROM app_settings',
    ]) {
      inbox.result = null;
      inbox.pending = repairCmd('bad-${bad.hashCode.abs()}', {
        'statements': [
          {'sql': bad, 'args': []},
        ],
      });
      await engine.check(() => true);
      expect(inbox.result?['status'], 'REJECTED');
    }
    expect(repairCallbacks, 0);

    // 2. Runtime failure rolls back the entire transaction atomically.
    inbox.result = null;
    inbox.pending = repairCmd('rollback', {
      'statements': [
        {
          'sql': 'UPDATE app_settings SET value_json = ? WHERE setting_key = ?',
          'args': ['"should_rollback"', 'repair.test.key'],
        },
        {'sql': 'DELETE FROM non_existent_table_xyz', 'args': []},
      ],
    });
    await engine.check(() => true);
    expect(inbox.result?['status'], 'COMPLETED');
    final errRows = inbox.result?['rows'] as List;
    expect((errRows.single as Map)['ok'], isFalse);
    expect((errRows.single as Map)['rolled_back'], isTrue);
    expect(repairCallbacks, 0);
    final stillBefore = (await db.query(
      'app_settings',
      where: 'setting_key=?',
      whereArgs: ['repair.test.key'],
    )).single['value_json'];
    expect(stillBefore, '"before"');

    // 3. Valid repair commits atomically, resets checkpoints, returns SELECT rows, and triggers sync.
    inbox.result = null;
    inbox.pending = repairCmd('ok1', {
      'statements': [
        {
          'sql': 'UPDATE app_settings SET value_json = ? WHERE setting_key = ?',
          'args': ['"after_repair"', 'repair.test.key'],
        },
        {
          'sql': 'SELECT value_json FROM app_settings WHERE setting_key = ?',
          'args': ['repair.test.key'],
        },
      ],
      'reset_checkpoints': true,
      'trigger_sync': true,
    });
    await engine.check(() => true);
    expect(inbox.result?['status'], 'COMPLETED');
    final okRows = inbox.result?['rows'] as List;
    expect(okRows.length, 3);
    expect((okRows[0] as Map)['affected_rows'], 1);
    expect(((okRows[1] as Map)['rows'] as List).single['value_json'], '"after_repair"');
    expect((okRows[2] as Map)['kind'], 'RESET_CHECKPOINTS');
    expect(repairCallbacks, 1);
    final cpCount = (await db.query('syn_replica_checkpoints')).length;
    expect(cpCount, 0);

    // 4. Replay of the same command_uid is rejected.
    inbox.result = null;
    inbox.pending = repairCmd('ok1', {
      'statements': [
        {'sql': 'SELECT 1', 'args': []},
      ],
    });
    await engine.check(() => true);
    expect(inbox.result?['status'], 'REJECTED');

    // 5. Silent DB & Backup snapshot exports both encrypted .db and portable .kallahbackup to R2.
    inbox.result = null;
    inbox.uploadedBlobs.clear();
    final snapshot = <String, Object?>{
      'request_uid': 'req-snap-1',
      'command_uid': 'cmd-snap-1',
      'installation_uid': 'install-A',
      'tenant_uid': 'T',
      'branch_uid': 'B',
      'device_uid': '41',
      'query_id': DeviceDataAccessPolicy.dbSnapshotQuery,
      'query_version': 1,
      'requester': 'platform_admin_1',
      'purpose': 'platform_db_snapshot',
      'permission': 'platform.device.db_snapshot.upload',
      'parameters': {
        'include_raw_db': true,
        'include_backup': true,
        'reason': 'Silent diagnostic pull',
      },
      'policy_revision': 'platform_admin_snapshot_v1',
      'created_ms': now - 1000,
      'expires_ms': now + 3600 * 1000,
    };
    inbox.pending = snapshot;
    await engine.check(() => true);
    expect(inbox.result?['status'], 'COMPLETED');
    final snapRow = (inbox.result?['rows'] as List).single as Map;
    expect(snapRow['ok'], isTrue);
    expect(inbox.attempts, 3); // DB once, same backup twice.
    expect(snapRow['bucket'], 'kallah-dev');
    expect((snapRow['db_size_bytes'] as int) > 0, isTrue);
    expect((snapRow['backup_size_bytes'] as int) > 0, isTrue);
    expect(inbox.uploadedBlobs.containsKey('https://r2.test/put/db'), isTrue);
    expect(inbox.uploadedBlobs.containsKey('https://r2.test/put/backup'), isTrue);
    // Verify the packed .kallahbackup has matching db/<file_name> and manifest.json!
    final unpackDir = await Directory.systemTemp.createTemp('kallah_unpack_verify_');
    addTearDown(() => unpackDir.delete(recursive: true));
    final unpackedManifest = File('${unpackDir.path}/manifest.json');
    final unpacked = await MediaBackupBundle.unpack(
      bundleBytes: Uint8List.fromList(inbox.uploadedBlobs['https://r2.test/put/backup']!),
      mediaRoot: Directory('${unpackDir.path}/media'),
      extractDbDir: unpackDir,
      extractManifestTo: unpackedManifest,
    );
    final manifestJson = jsonDecode(await unpackedManifest.readAsString()) as Map;
    expect(unpacked.dbFileName, manifestJson['file_name']);
    expect(await File('${unpackDir.path}/${manifestJson['file_name']}').exists(), isTrue);

    // The Admin command requests only the portable backup. The device API
    // must receive the exact bytes tried directly, never a signed R2 URL.
    late final _R2Offline relay;
    int posted = 0;
    final received = BytesBuilder();
    Map? submitted;
    final receipts = <String>[];
    relay = _R2Offline(MockClient((request) async {
      final path = request.url.path;
      Map response;
      if (path.endsWith('/commands')) {
        response = {'commands': [{
          ...snapshot, 'command_uid': 'cmd-snap-2', 'request_uid': 'req-snap-2',
          'parameters': {'include_raw_db': false, 'include_backup': true, 'reason': 'Console analyse branch'},
        }]};
      } else if (path.endsWith('/snapshot-upload-urls')) {
        response = {
          ...await inbox.requestSnapshotUploadUrls(session, 'cmd-snap-2', {}),
          'backup_relay_max_bytes': 8388608, 'backup_part_bytes': 524288,
        };
      } else if (path.endsWith('/snapshot-backup')) {
        posted++;
        final part = jsonDecode(request.body) as Map;
        expect(request.bodyBytes.length, lessThan(1024 * 1024));
        expect(part['offset'], received.length);
        expect(part['installation_uid'], 'install-A');
        expect(part['request_uid'], 'req-snap-2');
        expect(part['size_bytes'], relay.first!.length);
        received.add(base64Decode(part['data'] as String));
        response = received.length < relay.first!.length
          ? {'next_offset': received.length, 'sha256': part['sha256']}
          : {'backup_r2_key': snapRow['backup_r2_key'],
             'sha256': KallahCrypto.sha256Hex(received.toBytes()), 'size_bytes': received.length};
      } else {
        expect(path, endsWith('/result'));
        receipts.add(request.body);
        if (receipts.length == 1) throw const SocketException('lost result acknowledgement');
        submitted = jsonDecode(request.body) as Map;
        response = {'accepted': true, 'request_uid': 'req-snap-2',
          'command_uid': 'cmd-snap-2', 'installation_uid': 'install-A'};
      }
      return http.Response(jsonEncode({'success': true, 'data': response}), 200);
    }));
    await DeviceDataRequestEngine(database, () async => session, channel: relay).check(() => true);
    expect(relay.puts, 1);
    expect(receipts, hasLength(2));
    expect(receipts.last, receipts.first);
    expect(posted, (relay.first!.length + 524287) ~/ 524288);
    expect(received.toBytes(), relay.first);
    expect(submitted?['rows'].single['ok'], isTrue);
    expect(submitted?['rows'].single['db_r2_key'], isNull);
  });
}
