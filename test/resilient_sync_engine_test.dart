import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:app_kallah_pos/activation/secure_device_store.dart';
import 'package:app_kallah_pos/core/common/feature_json_store.dart';
import 'package:app_kallah_pos/core/common/print/bill_printer_config.dart';
import 'package:app_kallah_pos/core/common/print/printer_models.dart';
import 'package:app_kallah_pos/core/common/sync/business_transaction/business_transaction_engine.dart';
import 'package:app_kallah_pos/core/common/sync/infrastructure/infrastructure_engine.dart';
import 'package:app_kallah_pos/core/database/app_database.dart';
import 'package:app_kallah_pos/core/database/database_tables.dart';
import 'package:app_kallah_pos/features/administration/data_import_service.dart';

class _StubReplica implements BusinessReplica {
  _StubReplica(this.onPush);
  final Future<CommandReceipt> Function(Map<String, Object?> cmd) onPush;
  final List<String> pushedOps = [];

  @override
  String get installation => 'inst-test-1';
  @override
  String get epoch => 'epoch-1';
  @override
  int get filterVersion => 1;
  @override
  Set<String> get domains => const {'sales_document', 'branch_settings'};
  @override
  Set<String> domainsForPage(String page) => domains;

  @override
  Future<CommandReceipt> push(
    ActivationSession session,
    Map<String, Object?> command,
  ) async {
    pushedOps.add('${command['record_uid']}');
    return onPush(command);
  }

  @override
  Future<ChangePage> pull(
    ActivationSession session,
    String stream,
    int after,
  ) async => (
    epoch: epoch,
    stream: stream,
    after: after,
    changes: const <ReplicaChange>[],
    more: false,
  );

  @override
  Future<void> apply(Transaction txn, int branch, ReplicaChange change) async {}

  @override
  Future<void> acknowledge(
    ActivationSession session,
    String stream,
    int sequence,
  ) async {}
}

Future<(AppDatabase, int, ActivationSession, Directory)> _openTestDb() async {
  sqfliteFfiInit();
  final dir = await Directory.systemTemp.createTemp('kallah_resilient_sync_');
  final dbPath = '${dir.path}${Platform.pathSeparator}test.db';
  final key = base64UrlEncode(List<int>.generate(32, (i) => i + 1));
  final db = AppDatabase(
    databaseFactory: databaseFactoryFfiNoIsolate,
    databasePath: dbPath,
    databaseKey: key,
    tenantUid: '7',
    branchUid: '11',
    deviceId: 21,
    userId: 31,
  );
  final raw = await db.open();
  await db.upsertHostedBranch(
    hostedTenantUid: '7',
    hostedBranchUid: '11',
    hostedTenantName: 'KPS Bakery',
    hostedBranchCode: 'B11',
    hostedBranchName: 'Main',
    hostedBusinessType: 'bakery',
  );
  await db.applySystemRoster(
    devices: const [
      {
        'device_id': 21,
        'status': 'active',
        'label': 'Moto',
        'platform': 'android',
        'assigned_user_id': 31,
      },
    ],
    users: const [
      {
        'user_id': 31,
        'display_name': 'Owner',
        'role_code': 'owner',
        'status': 'active',
      },
    ],
  );
  final branchId = (await raw.query('org_branches', limit: 1)).single['branch_id']
      as int;
  final session = ActivationSession(
    username: 'owner',
    licenseKey: 'LD-TEST-0001',
    deviceKey: 'DA-TEST-0001',
    tenantUid: '7',
    branchUid: '11',
    deviceUid: '21',
    userId: 31,
    accessToken: 'tok-valid',
    refreshToken: 'ref-valid',
    expiresAt: DateTime.now().add(const Duration(hours: 2)),
    databaseKey: key,
    environment: 'dev',
  );
  return (db, branchId, session, dir);
}

void main() {
  test(
    'OneDrive-style non-blocking outbox: 409 on BA0004 quarantines BA0004 while BA0005 syncs immediately',
    () async {
      final (db, branchId, session, dir) = await _openTestDb();
      addTearDown(() async {
        await db.close();
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });

      final raw = await db.open();
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      final body1 = jsonEncode({
        'canonical_graph': {
          'version': 1,
          'rows': [
            {
              'table': 'pos_sales',
              'uid_col': 'sale_uid',
              'uid_val': 'sale-ba0004',
              'deleted': false,
              'row': {'sale_uid': 'sale-ba0004', 'sale_no': 'BA0004'},
            },
          ],
        },
      });
      final body2 = jsonEncode({
        'canonical_graph': {
          'version': 1,
          'rows': [
            {
              'table': 'pos_sales',
              'uid_col': 'sale_uid',
              'uid_val': 'sale-ba0005',
              'deleted': false,
              'row': {'sale_uid': 'sale-ba0005', 'sale_no': 'BA0005'},
            },
          ],
        },
      });
      final hash1 = sha256.convert(utf8.encode(body1)).toString();
      final hash2 = sha256.convert(utf8.encode(body2)).toString();

      await raw.insert('syn_replica_commands', {
        'branch_id': branchId,
        'record_uid': 'op-ba0004',
        'installation_uid': 'inst-test-1',
        'local_seq': 1,
        'aggregate_kind': 'sales_document',
        'aggregate_uid': 'sale-ba0004',
        'base_revision': 0,
        'actor_uid': '31',
        'policy_revision': 'pol-1',
        'function_key': 'sales.billing.post_bill',
        'command_body': body1,
        'request_hash': hash1,
        'state': 'PENDING',
        'next_attempt_ms': null,
        'record_version': 1,
        'modified_at_ms': now,
      });
      await raw.insert('syn_replica_commands', {
        'branch_id': branchId,
        'record_uid': 'op-ba0005',
        'installation_uid': 'inst-test-1',
        'local_seq': 2,
        'aggregate_kind': 'sales_document',
        'aggregate_uid': 'sale-ba0005',
        'base_revision': 0,
        'actor_uid': '31',
        'policy_revision': 'pol-1',
        'function_key': 'sales.billing.post_bill',
        'command_body': body2,
        'request_hash': hash2,
        'state': 'PENDING',
        'next_attempt_ms': null,
        'record_version': 1,
        'modified_at_ms': now,
      });

      var failFirst = true;
      final replica = _StubReplica((cmd) async {
        final op = '${cmd['record_uid']}';
        if (op == 'op-ba0004' && failFirst) {
          throw const BackendHttpError(
            409,
            code: 'SYNC_V2_CANONICAL_PROJECTION_REQUIRED',
            message: 'Simulated 409 on BA0004',
          );
        }
        return (
          operation: op,
          hash: '${cmd['request_hash']}',
          status: 'APPLIED',
        );
      });

      final engine = BusinessTransactionEngine(
        db,
        () async => session,
        replica: replica,
      );

      // Push pass 1: BA0004 hits 409 -> quarantined with backoff; BA0005 MUST still push & apply!
      final pushed = await engine.run(
        active: () => true,
        push: true,
        enabledDomains: const {'sales_document'},
      );
      expect(pushed, isTrue);
      expect(replica.pushedOps, ['op-ba0004', 'op-ba0005']);

      final itemsAfterPass1 = await engine.inspectOutboxItems();
      expect(itemsAfterPass1.length, 1);
      expect(itemsAfterPass1.single.recordUid, 'op-ba0004');
      expect(itemsAfterPass1.single.label, 'Bill BA0004');
      expect(itemsAfterPass1.single.isHeld, isTrue);
      expect(itemsAfterPass1.single.errorMessage, 'Simulated 409 on BA0004');
      expect(itemsAfterPass1.single.isBackedOff, isTrue);

      // Server bug is fixed -> user taps Retry Now -> clearBackoffForRetry unlocks BA0004!
      failFirst = false;
      final cleared = await engine.clearBackoffForRetry();
      expect(cleared, 1);
      final pushed2 = await engine.run(
        active: () => true,
        push: true,
        enabledDomains: const {'sales_document'},
      );
      expect(pushed2, isTrue);
      final itemsAfterPass2 = await engine.inspectOutboxItems();
      expect(itemsAfterPass2, isEmpty);
    },
  );

  test(
    'BranchSettingsDomainAdapter accepts print categories & feature config keys',
    () {
      expect(
        BranchSettingsDomainAdapter.allowedKeys,
        containsAll([
          'inventory.print_categories',
          'inventory.product_print_rules',
          'ext.feature_config',
        ]),
      );
    },
  );

  test(
    'Shared open fin_cash_sessions context in pending sale does not block pulling peer cash sale',
    () async {
      final (db, branchId, session, dir) = await _openTestDb();
      addTearDown(() async {
        await db.close();
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final raw = await db.open();
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      final userId = (await raw.query('org_users', limit: 1)).single['user_id']
          as int;

      // Insert open cash session locally.
      await raw.insert('fin_cash_sessions', {
        'cash_session_uid': 'sess-shared-1',
        'branch_id': branchId,
        'drawer_code': 'SA0001',
        'opened_by_user_id': userId,
        'opening_paise': 200000,
        'status': 'OPEN',
        'opened_at_ms': now - 60000,
        'last_updated': now,
        'sync_status': 'SYNCED',
      });

      // Local pending cash sale BA0004 referencing sess-shared-1.
      final pendingBody = jsonEncode({
        'canonical_graph': {
          'version': 1,
          'rows': [
            {
              'table': 'fin_cash_sessions',
              'uid_col': 'cash_session_uid',
              'uid_val': 'sess-shared-1',
              'deleted': false,
              'row': {
                'cash_session_uid': 'sess-shared-1',
                'drawer_code': 'SA0001',
                'opened_by_user_uid': 'system:user:7:31',
                'opening_paise': 200000,
                'status': 'OPEN',
                'opened_at_ms': now - 60000,
              },
            },
            {
              'table': 'pos_sales',
              'uid_col': 'sale_uid',
              'uid_val': 'sale-local-ba4',
              'deleted': false,
              'row': {'sale_uid': 'sale-local-ba4', 'sale_no': 'BA0004'},
            },
          ],
        },
      });
      await raw.insert('syn_replica_commands', {
        'branch_id': branchId,
        'record_uid': 'op-local-ba4',
        'installation_uid': 'inst-test-1',
        'local_seq': 1,
        'aggregate_kind': 'sales_document',
        'aggregate_uid': 'sale-local-ba4',
        'base_revision': 0,
        'actor_uid': '31',
        'policy_revision': 'pol-1',
        'function_key': 'sales.billing.post_bill',
        'command_body': pendingBody,
        'request_hash': sha256.convert(utf8.encode(pendingBody)).toString(),
        'state': 'PENDING',
        'record_version': 1,
        'modified_at_ms': now,
      });

      // Incoming peer cash sale BB0001 from another device referencing the SAME sess-shared-1!
      final peerChange = (
        sequence: 5,
        domain: 'sales_document',
        tenantUid: '7',
        branchUid: '11',
        aggregateUid: 'sale-peer-bb1',
        baseRevision: 0,
        revision: 1,
        aggregate: <String, Object?>{
          'canonical_graph': {
            'version': 1,
            'rows': [
              {
                'table': 'fin_cash_sessions',
                'uid_col': 'cash_session_uid',
                'uid_val': 'sess-shared-1',
                'deleted': false,
                'row': {
                  'cash_session_uid': 'sess-shared-1',
                  'drawer_code': 'SA0001',
                  'opened_by_user_uid': 'system:user:7:31',
                  'opening_paise': 200000,
                  'status': 'OPEN',
                  'opened_at_ms': now - 60000,
                },
              },
              {
                'table': 'pos_sales',
                'uid_col': 'sale_uid',
                'uid_val': 'sale-peer-bb1',
                'deleted': false,
                'row': {
                  'sale_uid': 'sale-peer-bb1',
                  'sale_no': 'BB0001',
                  'status': 'POSTED',
                  'sub_total_paise': 2500,
                  'discount_paise': 0,
                  'tax_paise': 0,
                  'total_paise': 2500,
                  'created_at_ms': now,
                  'posted_at_ms': now,
                },
              },
            ],
          },
        },
      );

      // Must apply cleanly WITHOUT throwing ReplicaHold('graph_blocked_by_local_work')!
      await raw.transaction((txn) async {
        await ModuleDomainAdapter.apply(txn, branchId, peerChange);
      });

      final pulled = await raw.query(
        'pos_sales',
        where: 'sale_uid=?',
        whereArgs: ['sale-peer-bb1'],
      );
      expect(pulled.length, 1);
      expect(pulled.single['sale_no'], 'BB0001');
    },
  );

  test(
    'Conflict resolution: Use Hosting discards conflicted setting & Force Sync Mine requeues with force_overwrite',
    () async {
      final (db, branchId, session, dir) = await _openTestDb();
      addTearDown(() async {
        await db.close();
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final raw = await db.open();
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      final body1 = jsonEncode({
        'action': 'upsert',
        'setting_code': 'admin.business.receipt_template',
        'value': {'header': 'Moto'},
      });
      final body2 = jsonEncode({
        'action': 'upsert',
        'setting_code': 'admin.business.tax_defaults',
        'value': {'gst': true},
      });
      await raw.insert('syn_replica_commands', {
        'branch_id': branchId,
        'record_uid': 'op-conf-1',
        'installation_uid': 'inst-test-1',
        'local_seq': 1,
        'aggregate_kind': 'branch_settings',
        'aggregate_uid': 'bset:11:admin.business.receipt_template',
        'base_revision': 0,
        'actor_uid': '31',
        'policy_revision': 'pol-1',
        'function_key': 'admin.manage',
        'command_body': body1,
        'request_hash': sha256.convert(utf8.encode(body1)).toString(),
        'state': 'CONFLICT',
        'record_version': 1,
        'modified_at_ms': now,
      });
      await raw.insert('syn_replica_commands', {
        'branch_id': branchId,
        'record_uid': 'op-conf-2',
        'installation_uid': 'inst-test-1',
        'local_seq': 2,
        'aggregate_kind': 'branch_settings',
        'aggregate_uid': 'bset:11:admin.business.tax_defaults',
        'base_revision': 0,
        'actor_uid': '31',
        'policy_revision': 'pol-1',
        'function_key': 'admin.manage',
        'command_body': body2,
        'request_hash': sha256.convert(utf8.encode(body2)).toString(),
        'state': 'CONFLICT',
        'record_version': 1,
        'modified_at_ms': now,
      });

      final engine = BusinessTransactionEngine(
        db,
        () async => session,
        replica: _StubReplica(
          (cmd) async => (
            operation: '${cmd['record_uid']}',
            hash: '${cmd['request_hash']}',
            status: 'APPLIED',
          ),
        ),
      );

      final items = await engine.inspectOutboxItems();
      expect(items.length, 2);
      expect(items.every((i) => i.canForceSync && i.canUseHosting), isTrue);

      // 1. Use Hosting discards op-conf-1 cleanly (soft-delete).
      expect(await engine.resolveConflictUseHosting('op-conf-1'), isTrue);
      // 2. Force Sync Mine soft-deletes op-conf-2 and creates a fresh PENDING force_overwrite command.
      expect(await engine.resolveConflictForceSyncMine('op-conf-2'), isTrue);

      final remaining = await engine.inspectOutboxItems();
      expect(remaining.length, 1);
      expect(remaining.single.state, 'PENDING');
      expect(remaining.single.recordUid.startsWith('force-'), isTrue);

      final forcedRow = (await raw.query(
        'syn_replica_commands',
        where: 'record_uid=?',
        whereArgs: [remaining.single.recordUid],
      )).single;
      final forcedBody = jsonDecode('${forcedRow['command_body']}') as Map;
      expect(forcedBody['force_overwrite'], isTrue);
      expect(
        forcedRow['aggregate_uid'],
        'bset:11:admin.business.tax_defaults',
      );
    },
  );

  test(
    'BranchSettingsDomainAdapter mirrors canonical bset identity for legacy aggregate UIDs',
    () async {
      final (db, branchId, _, dir) = await _openTestDb();
      addTearDown(() async {
        await db.close();
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final raw = await db.open();
      await raw.transaction((txn) async {
        await BranchSettingsDomainAdapter.applyChange(txn, branchId, (
          domain: 'branch_settings',
          aggregateUid: 'legacy-uuid-receipt-1',
          revision: 3,
          baseRevision: 2,
          sequence: 10,
          branchUid: '11',
          tenantUid: '7',
          aggregate: const {
            'setting_code': 'admin.business.receipt_template',
            'owner_scope': 'BRANCH',
            'config_version': 3,
            'value': {'header_note': 'KPS'},
            'deleted': false,
          },
        ));
      });
      final nextRev = await BusinessTransactionEngine.nextCommandRevision(
        raw,
        branch: branchId,
        installation: 'inst-a',
        domain: 'branch_settings',
        aggregate: 'bset:11:admin.business.receipt_template',
      );
      expect(nextRev, 3);
    },
  );

  test(
    'sales_document snapshot does not fail on locally CLOSED fin_cash_sessions or sub-second timestamp truncation',
    () async {
      final (db, branchId, _, dir) = await _openTestDb();
      addTearDown(() async {
        await db.close();
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final raw = await db.open();
      final userId = (await raw.query('org_users', limit: 1)).single['user_id']
          as int;
      final baseSecMs = 1765712345000;
      final localMs = baseSecMs + 678;

      // Local CLOSED cash session + POSTED cash sale with non-zero milliseconds.
      await raw.insert('fin_cash_sessions', {
        'cash_session_uid': 'sess-closed-1',
        'branch_id': branchId,
        'drawer_code': 'SA0001',
        'opened_by_user_id': userId,
        'closed_by_user_id': userId,
        'opening_paise': 200000,
        'closing_paise': 250000,
        'status': 'CLOSED',
        'opened_at_ms': localMs - 60000,
        'closed_at_ms': localMs,
        'last_updated': localMs,
        'sync_status': 'SYNCED',
      });
      await raw.insert('pos_sales', {
        'sale_uid': 'sale-closed-drawer-1',
        'branch_id': branchId,
        'sale_no': 'BA0099',
        'status': 'POSTED',
        'sub_total_paise': 5000,
        'discount_paise': 0,
        'tax_paise': 0,
        'total_paise': 5000,
        'created_at_ms': localMs,
        'last_updated': localMs,
        'sync_status': 'SYNCED',
      });
      await raw.delete('syn_queue');

      // Hosting snapshot replays the historical sales_document with OPEN drawer
      // context and MySQL-truncated (.000) timestamps.
      await raw.transaction((txn) async {
        await ModuleDomainAdapter.apply(txn, branchId, (
          domain: 'sales_document',
          aggregateUid: 'sale-closed-drawer-1',
          revision: 1,
          baseRevision: 0,
          sequence: 50,
          branchUid: '11',
          tenantUid: '7',
          aggregate: {
            'canonical_graph': {
              'version': 1,
              'rows': [
                {
                  'table': 'fin_cash_sessions',
                  'uid_col': 'cash_session_uid',
                  'uid_val': 'sess-closed-1',
                  'deleted': false,
                  'row': {
                    'cash_session_uid': 'sess-closed-1',
                    'drawer_code': 'SA0001',
                    'opened_by_user_uid': 'system:user:7:$userId',
                    'closed_by_user_uid': null,
                    'opening_paise': 200000,
                    'closing_paise': null,
                    'status': 'OPEN',
                    'opened_at_ms': baseSecMs - 60000,
                    'closed_at_ms': null,
                  },
                },
                {
                  'table': 'pos_sales',
                  'uid_col': 'sale_uid',
                  'uid_val': 'sale-closed-drawer-1',
                  'deleted': false,
                  'row': {
                    'sale_uid': 'sale-closed-drawer-1',
                    'sale_no': 'BA0099',
                    'status': 'POSTED',
                    'sub_total_paise': 5000,
                    'discount_paise': 0,
                    'tax_paise': 0,
                    'total_paise': 5000,
                    'created_at_ms': baseSecMs,
                  },
                },
              ],
            },
          },
        ));
      });

      // Local CLOSED cash session must remain CLOSED and intact.
      final sessionAfter = (await raw.query(
        'fin_cash_sessions',
        where: 'cash_session_uid=?',
        whereArgs: ['sess-closed-1'],
      )).single;
      expect(sessionAfter['status'], 'CLOSED');
      expect(sessionAfter['closing_paise'], 250000);

      // Descriptive notes difference on inv_stock_movements must not block
      // sales_document snapshot replay when qty/item/reason match.
      final existingUnit = await raw.query('mst_units', limit: 1);
      final unitId = existingUnit.isNotEmpty
          ? existingUnit.single['unit_id'] as int
          : await raw.insert('mst_units', {
              'unit_uid': 'unit-pcs-1',
              'unit_code': 'PCS',
              'unit_name': 'Pieces',
              'last_updated': localMs,
              'sync_status': 'SYNCED',
            });
      final itemId = await raw.insert('mst_items', {
        'tenant_uid': '7',
        'item_uid': 'host:item:1',
        'item_code': 'ITM1',
        'item_name': 'Item 1',
        'item_type': 'PRODUCT',
        'unit_id': unitId,
        'last_updated': localMs,
        'sync_status': 'SYNCED',
      });
      await raw.insert('mst_branch_items', {
        'branch_item_uid': 'bi-1',
        'branch_id': branchId,
        'item_id': itemId,
        'last_updated': localMs,
        'sync_status': 'SYNCED',
      });
      final saleId = (await raw.query(
        'pos_sales',
        columns: ['sale_id'],
        where: 'sale_uid=?',
        whereArgs: ['sale-closed-drawer-1'],
      )).single['sale_id'] as int;
      final saleLineId = await raw.insert('pos_sale_lines', {
        'sale_line_uid': 'line-note-1',
        'sale_id': saleId,
        'line_no': 1,
        'item_id': itemId,
        'item_name_snapshot': 'Item 1',
        'unit_code_snapshot': 'PCS',
        'qty_milli': 1000,
        'unit_price_paise': 5000,
        'line_total_paise': 5000,
        'last_updated': localMs,
        'sync_status': 'SYNCED',
      });
      // Unlinked '[SALE]' ADJUSTMENT placeholder created by InventoryDomainAdapter
      // when inv_stock_movement arrives before its sales_document must be
      // promoted cleanly to the real linked SALE movement once sales_document arrives.
      await raw.insert('inv_stock_movements', {
        'movement_uid': 'mov-note-1',
        'branch_id': branchId,
        'item_id': itemId,
        'sale_line_id': null,
        'reason': 'ADJUSTMENT',
        'qty_delta_milli': -1000,
        'notes': '[SALE]',
        'movement_at_ms': localMs,
        'last_updated': localMs,
        'sync_status': 'SYNCED',
      });
      await raw.delete('syn_queue');
      await raw.transaction((txn) async {
        await ModuleDomainAdapter.apply(txn, branchId, (
          domain: 'sales_document',
          aggregateUid: 'sale-closed-drawer-1',
          revision: 2,
          baseRevision: 1,
          sequence: 51,
          branchUid: '11',
          tenantUid: '7',
          aggregate: {
            'canonical_graph': {
              'version': 1,
              'rows': [
                {
                  'table': 'inv_stock_movements',
                  'uid_col': 'movement_uid',
                  'uid_val': 'mov-note-1',
                  'deleted': false,
                  'row': {
                    'movement_uid': 'mov-note-1',
                    'item_uid': 'host:item:1',
                    'sale_line_uid': 'line-note-1',
                    'reason': 'SALE',
                    'qty_delta_milli': -1000,
                    'notes': null,
                    'movement_at_ms': baseSecMs,
                  },
                },
              ],
            },
          },
        ));
      });
      final movAfter = (await raw.query(
        'inv_stock_movements',
        where: 'movement_uid=?',
        whereArgs: ['mov-note-1'],
      )).single;
      expect(movAfter['reason'], 'SALE');
      expect(movAfter['sale_line_id'], saleLineId);
      expect(movAfter['notes'], isNull);
    },
  );

  test(
    'Portable branch-scoped SQLCipher backup restores across different devices in same tenant+branch and blocks other branches',
    () async {
      final (dbA, branchIdA, _, dirA) = await _openTestDb();
      final dirB = await Directory.systemTemp.createTemp('kallah_backup_devB_');
      final dirC = await Directory.systemTemp.createTemp('kallah_backup_devC_');
      final backupRootA = Directory('${dirA.path}${Platform.pathSeparator}bak');
      final backupRootB = Directory('${dirB.path}${Platform.pathSeparator}bak');
      addTearDown(() async {
        await dbA.close();
        for (final d in [dirA, dirB, dirC]) {
          if (d.existsSync()) d.deleteSync(recursive: true);
        }
      });

      // Seed a customer on Device 21 (Key A) and grant backup/restore features.
      final rawA = await dbA.open();
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      await rawA.insert('mst_parties', {
        'tenant_uid': '7',
        'branch_id': branchIdA,
        'party_uid': 'cust-cross-dev-1',
        'party_type': 'CUSTOMER',
        'party_name': 'Cross-Device Customer',
        'last_updated': now,
        'sync_status': 'SYNCED',
      });
      await rawA.delete('syn_queue');

      // Export portable backup directly from Device 21 (Key A).
      final portablePath =
          '${backupRootA.path}${Platform.pathSeparator}kallah_portable.db';
      await backupRootA.create(recursive: true);
      await dbA.exportBranchPortableCopy(portablePath);
      final portableBytes = await File(portablePath).readAsBytes();
      // Must be SQLCipher-encrypted (never plaintext SQLite).
      expect(
        utf8.decode(portableBytes.take(16).toList(), allowMalformed: true),
        isNot(contains('SQLite format 3')),
      );

      // Device 22 on SAME tenant='7', branch='11' with a COMPLETELY DIFFERENT random Key B!
      final keyB = base64UrlEncode(List<int>.generate(32, (i) => 200 - i));
      final dbPathB = '${dirB.path}${Platform.pathSeparator}deviceB.db';
      final dbB = AppDatabase(
        databaseFactory: databaseFactoryFfiNoIsolate,
        databasePath: dbPathB,
        databaseKey: keyB,
        tenantUid: '7',
        branchUid: '11',
        deviceId: 22,
        userId: 31,
      );
      addTearDown(() async => dbB.close());
      await dbB.open();
      await dbB.close();

      // Re-encrypt Device 21's portable backup into Device 22's own Key B!
      await dbB.importBranchPortableCopy(portablePath, dbPathB);
      final rawB = await dbB.open();
      final restored = await rawB.query(
        'mst_parties',
        where: 'party_uid=?',
        whereArgs: ['cust-cross-dev-1'],
      );
      expect(restored.length, 1);
      expect(restored.single['party_name'], 'Cross-Device Customer');

      // Device 23 on DIFFERENT branch='99' must NOT be able to decrypt Device 21's backup!
      final keyC = base64UrlEncode(List<int>.generate(32, (i) => 100 + i));
      final dbPathC = '${dirC.path}${Platform.pathSeparator}deviceC.db';
      final dbC = AppDatabase(
        databaseFactory: databaseFactoryFfiNoIsolate,
        databasePath: dbPathC,
        databaseKey: keyC,
        tenantUid: '7',
        branchUid: '99',
        deviceId: 23,
        userId: 31,
      );
      addTearDown(() async => dbC.close());
      expect(
        () => dbC.importBranchPortableCopy(portablePath, dbPathC),
        throwsA(anything),
      );
      // Verify AdminBackupRecord portableBranchKey flag defaults safely.
      expect(
        AdminBackupRecord(
          directoryPath: backupRootB.path,
          filePath: portablePath,
          fileName: 'kallah_portable.db',
          tenantUid: '7',
          branchUid: '11',
          deviceId: 21,
          schemaVersion: DatabaseTables.version,
          byteSize: portableBytes.length,
          sha256: sha256.convert(portableBytes).toString(),
          createdAtMs: now,
          integrity: 'ok',
          portableBranchKey: true,
        ).portableBranchKey,
        isTrue,
      );
    },
  );

  test(
    'Branch settings sync without overwriting device-local thermal calibration',
    () async {
      final (db, branchId, _, dir) = await _openTestDb();
      addTearDown(() async {
        await db.close();
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });

      SharedPreferences.setMockInitialValues({});
      addTearDown(() => SharedPreferences.setMockInitialValues({}));
      // Default margins before calibration
      final initial = await ThermalMarginStore.load(db);
      expect(initial.leftMm58, 2.0);
      expect(initial.rightMm58, 2.0);

      // Save calibrated margins on Device A
      const calibrated = ThermalMarginConfig(
        leftMm58: 6.5,
        rightMm58: 1.5,
        leftMm80: 4.0,
        rightMm80: 3.0,
      );
      await ThermalMarginStore.save(db, calibrated);
      final loaded = await ThermalMarginStore.load(db);
      expect(loaded.leftMm58, 6.5);
      expect(loaded.rightMm58, 1.5);
      expect(loaded.leftMm80, 4.0);
      expect(loaded.rightMm80, 3.0);

      final fmt58 = BillPrinterConfig.thermalPageFormat(
        PrinterLayout.thermal58,
        loaded,
      )!;
      expect(fmt58.marginLeft, closeTo(6.5 * 72 / 25.4, 0.01));
      expect(fmt58.marginRight, closeTo(1.5 * 72 / 25.4, 0.01));

      // Peer device receives ext.feature_config via branch_settings v2 sync
      final raw = await db.open();
      await raw.transaction((txn) async {
        await BranchSettingsDomainAdapter.applyChange(txn, branchId, (
          domain: 'branch_settings',
          aggregateUid: 'bset:11:ext.feature_config',
          revision: 2,
          baseRevision: 1,
          sequence: 99,
          branchUid: '11',
          tenantUid: '7',
          aggregate: {
            'setting_code': 'ext.feature_config',
            'owner_scope': 'BRANCH',
            'config_version': 2,
            'value': {
              'thermal_layout_margins': {
                'left_mm_58': 5.0,
                'right_mm_58': 2.0,
                'left_mm_80': 3.5,
                'right_mm_80': 2.5,
              },
            },
            'deleted': false,
          },
        ));
      });
      // Preserve the peer data in SQLite for older clients, but do not
      // replace the printer calibration stored on this physical device.
      final branch = (await raw.query(
        'app_settings',
        columns: ['value_json', 'sync_status'],
        where: 'scope_type=? AND scope_uid=? AND setting_key=?',
        whereArgs: ['BRANCH', '11', 'ext.feature_config'],
      )).single;
      expect(branch['sync_status'], 'SYNCED');
      final settings = jsonDecode(branch['value_json'] as String) as Map;
      expect(settings['thermal_layout_margins'], {
        'left_mm_58': 5.0,
        'right_mm_58': 2.0,
        'left_mm_80': 3.5,
        'right_mm_80': 2.5,
      });
      final local = await ThermalMarginStore.load(db);
      expect(local.leftMm58, calibrated.leftMm58);
      expect(local.rightMm58, calibrated.rightMm58);
      expect(local.leftMm80, calibrated.leftMm80);
      expect(local.rightMm80, calibrated.rightMm80);
    },
  );
}
