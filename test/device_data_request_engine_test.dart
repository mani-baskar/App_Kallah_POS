import 'dart:convert';

import 'package:app_kallah_pos/activation/secure_device_store.dart';
import 'package:app_kallah_pos/core/common/device_data_access/device_data_access_policy.dart';
import 'package:app_kallah_pos/core/common/device_data_access/device_data_request_engine.dart';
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
}

void main() {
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
  });
}
