import 'dart:async' show TimeoutException;
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io' show HttpException, SocketException, TlsException;

import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../../../../activation/secure_device_store.dart';
import '../../../../features/inventory/inventory_service.dart';
import '../../../database/app_database.dart';
import '../../../config/app_environment.dart';
import '../infrastructure/infrastructure_engine.dart';
import '../sync_health_models.dart';
import '../sync_policy.dart';
import '../../regional_name_service.dart';

export '../sync_health_models.dart';

part 'replica/contracts.dart';
part 'replica/http_replica.dart';
part 'replica/transfer.dart';
part 'replica/outbox.dart';
part 'replica/reconciliation.dart';
part 'adapters/customers.dart';
part 'adapters/branch_settings.dart';
part 'adapters/work_items.dart';
part 'adapters/inventory.dart';
part 'adapters/local_commands.dart';
part 'adapters/relationships.dart';
part 'adapters/operational.dart';
part 'adapters/module_graph.dart';

/// Public boundary for atomic local writes, scoped recovery and peer sync.
/// Replica parts own the transport and queue. Adapters own row validation
/// and application to the local branch.
class BusinessTransactionEngine with _Outbox {
  BusinessTransactionEngine(
    this.database,
    this.sessionProvider, {
    this.replica,
    this.writeLeases,
    this.onDataApplied,
  });
  @override
  final AppDatabase database;
  final Future<ActivationSession> Function() sessionProvider;
  @override
  final BusinessReplica? replica;
  final WriteLeaseAuthority? writeLeases;
  @override
  final void Function()? onDataApplied;
  static const batch = 10;
  DateTime? _lastReport;
  Future<void> _reportHeld(ActivationSession session, String domain, String uid, String status) async {
    final adapter = replica;
    if (adapter is! HttpBusinessReplica || (_lastReport != null &&
        DateTime.now().difference(_lastReport!) < const Duration(minutes: 5))) return;
    _lastReport = DateTime.now();
    try {
      await adapter.reportIssue(session, domain: domain, uid: uid,
          status: status, reason: 'automatic', message: 'Record held during sync')
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // The original record remains durable even when diagnostics are offline.
    }
  }
  static const maxChanges = 50;

  bool get compatible => replica?.domains.isNotEmpty == true;

  /// Reserve the next causal revision without advancing the applied pull cursor.
  /// An APPLIED command or an earlier offline command consumes one revision;
  /// a conflict needs reconciliation before another edit can be queued.
  static Future<int> nextCommandRevision(
    DatabaseExecutor db, {
    required int branch,
    required String installation,
    required String domain,
    required String aggregate,
  }) async {
    final identity = await db.query(
      'syn_replica_identity',
      columns: ['server_revision'],
      where: 'branch_id=? AND entity_kind=? AND entity_uid=?',
      whereArgs: [branch, domain, aggregate],
      limit: 1,
    );
    var revision = identity.firstOrNull?['server_revision'] as int? ?? 0;
    final commands = await db.query(
      'syn_replica_commands',
      columns: ['installation_uid', 'base_revision', 'state'],
      where:
          'branch_id=? AND aggregate_kind=? AND aggregate_uid=? '
          'AND deleted_at_ms IS NULL',
      whereArgs: [branch, domain, aggregate],
      orderBy: 'base_revision, local_seq',
    );
    for (final command in commands) {
      if (command['state'] != 'APPLIED' && command['state'] != 'PENDING') {
        throw const ReplicaHold('aggregate_reconciliation_required');
      }
      if (command['state'] == 'APPLIED') {
        final next = (command['base_revision'] as int) + 1;
        if (next > revision) revision = next;
      }
    }
    for (final command in commands.where((c) => c['state'] == 'PENDING')) {
      if (command['installation_uid'] != installation ||
          command['base_revision'] != revision) {
        throw const ReplicaHold('aggregate_reconciliation_required');
      }
      revision++;
    }
    return revision;
  }

  // A module with an approved command adapter can save while offline. The
  // domain checks its signed write lease and business invariants in this
  // transaction and uses the supplied branch for all parent resolution.
  Future<void> commit(LocalBusinessCommand command) async {
    await database.transaction((txn) => commitInTransaction(txn, command));
  }

  /// Reuses the verified command writer inside an owning bulk transaction.
  Future<void> commitInTransaction(
    Transaction txn,
    LocalBusinessCommand command,
  ) async {
    final adapter = replica;
    if (adapter == null ||
        !adapter.domains.contains(command.domain) ||
        adapter.installation != command.installation ||
        command.installation.isEmpty ||
        command.operation.isEmpty ||
        command.operation.length > 128 ||
        command.aggregate.isEmpty ||
        command.baseRevision < 0 ||
        command.actor.isEmpty ||
        command.function.isEmpty ||
        command.policyRevision.isEmpty ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(command.sha256)) {
      throw StateError('Unsupported or incomplete business command');
    }
    final branch = await _branch(txn);
    final authority = writeLeases;
    if (authority == null || authority.installation != command.installation) {
      throw StateError('Verified write lease required');
    }
    final storedRows = await txn.query(
      'sys_policy_leases',
      columns: ['signed_envelope'],
      where: "branch_id=? AND installation_uid=? AND actor_uid=? AND purpose='business_write' AND deleted_at_ms IS NULL",
      whereArgs: [branch, command.installation, command.actor],
    );
    if (storedRows.isEmpty) {
      throw StateError(
        'Device write lease is not loaded yet. Tap Sync once to refresh device access.',
      );
    }
    final stored = storedRows.first;
    final lease = await authority.validate(
      stored['signed_envelope'] as String,
      database.tenantUid!,
      database.branchUid!,
      database.deviceId!.toString(),
    );
    if (lease.actor != command.actor ||
        lease.revision != command.policyRevision ||
        !lease.functions.contains(command.function)) {
      throw StateError('Function outside verified write lease');
    }
    await command.requirePermission(txn, branch);
    final previous = (await txn.query(
      'syn_replica_commands',
      where: 'branch_id=? AND record_uid=?',
      whereArgs: [branch, command.operation],
    )).firstOrNull;
    if (previous != null) {
      if (command is InventoryBusinessCommand) {
        command.restoreCapturedBody(
          previous['command_body'] as String,
          previous['request_hash'] as String,
        );
      }
      if (previous['installation_uid'] != command.installation ||
          previous['request_hash'] != command.sha256 ||
          previous['command_body'] != command.canonicalBody ||
          previous['aggregate_kind'] != command.domain ||
          previous['aggregate_uid'] != command.aggregate ||
          previous['base_revision'] != command.baseRevision ||
          previous['actor_uid'] != command.actor ||
          previous['policy_revision'] != command.policyRevision ||
          previous['function_key'] != command.function) {
        throw StateError('Operation UID already belongs to another command');
      }
      return;
    }
    final expectedRevision = await nextCommandRevision(
      txn,
      branch: branch,
      installation: command.installation,
      domain: command.domain,
      aggregate: command.aggregate,
    );
    if (command.baseRevision != expectedRevision) {
      throw const ReplicaHold('aggregate_revision_changed_retry');
    }
    final next = (await txn.rawQuery(
      'SELECT COALESCE(MAX(local_seq),0)+1 AS seq FROM syn_replica_commands '
      'WHERE branch_id=? AND installation_uid=?',
      [branch, command.installation],
    )).single['seq'];
    // Suppress legacy v1 syn_queue capture during v2 aggregate writes so a
    // single business action emits only one immutable syn_replica_commands row.
    final suppressMarker =
        (await txn.rawQuery('SELECT lower(hex(randomblob(16))) AS uid'))
                .single['uid']
            as String;
    await txn.insert('syn_queue', {
      'event_uid': suppressMarker,
      'direction': 'PULL',
      'table_name': 'syn_replica_commands',
      'record_uid': command.operation,
      'changes_json': '{}',
      'device_uid': (database.deviceId ?? 0).toString(),
      'branch_uid': database.branchUid ?? '',
      'created_at': DateTime.now().toUtc().millisecondsSinceEpoch,
      'status': 'APPLYING',
    });
    await command.writeAggregateAndAudit(txn, branch);
    await txn.delete(
      'syn_queue',
      where: 'event_uid=?',
      whereArgs: [suppressMarker],
    );
    await txn.insert('syn_replica_commands', {
      'branch_id': branch,
      'record_uid': command.operation,
      'installation_uid': command.installation,
      'local_seq': next,
      'aggregate_kind': command.domain,
      'aggregate_uid': command.aggregate,
      'base_revision': command.baseRevision,
      'actor_uid': command.actor,
      'policy_revision': command.policyRevision,
      'function_key': command.function,
      'command_body': command.canonicalBody,
      'request_hash': command.sha256,
      'state': 'PENDING',
      'modified_at_ms': DateTime.now().millisecondsSinceEpoch,
    });
  }

  @override
  Future<int> _branch(DatabaseExecutor db) async =>
      (await db.query(
            'org_branches',
            columns: ['branch_id'],
            where: 'tenant_uid=? AND branch_uid=? AND is_active=1',
            whereArgs: [database.tenantUid, database.branchUid],
          )).single['branch_id']
          as int;

  Future<Object?> _beginApply(
    Transaction txn,
    String stream,
    ActivationSession session,
  ) async {
    final marker = (await txn.rawQuery(
      'SELECT lower(hex(randomblob(16))) AS uid',
    )).single['uid'];
    await txn.insert('syn_queue', {
      'event_uid': marker,
      'direction': 'PULL',
      'table_name': 'syn_replica_identity',
      'record_uid': stream,
      'changes_json': '{}',
      'device_uid': session.deviceUid,
      'branch_uid': session.branchUid,
      'created_at': DateTime.now().millisecondsSinceEpoch,
      'status': 'APPLYING',
    });
    return marker;
  }

  Future<void> enqueueLegacyInventory(Set<String> enabledDomains) async {
    if (writeLeases == null || !enabledDomains.contains('inv_product')) return;
    await database.transaction((txn) {
      return InventoryService.forImport(
        database,
        txn,
        commitInTransaction,
      ).queueLegacyImport(enabledDomains);
    });
  }

  Map<String, Object?>? lastRecordSyncIssue;

  Future<String> reportLastRecordSyncIssue({String? overrideMessage}) async {
    final adapter = replica;
    final issue = lastRecordSyncIssue;
    if (adapter is! HttpBusinessReplica || issue == null) {
      return 'No sync error details available to send.';
    }
    final session = await sessionProvider();
    final res = await adapter.reportIssue(
      session,
      domain: '${issue['aggregate_kind'] ?? 'unknown'}',
      uid: '${issue['aggregate_uid'] ?? ''}',
      status: '${issue['status'] ?? 'error'}',
      reason: issue['reason'] as String?,
      diff: issue['diff'],
      label: issue['label'] as String?,
      message: overrideMessage ?? '${issue['message'] ?? ''}',
    );
    final reportId = '${res['report_id'] ?? ''}';
    return reportId.isEmpty
        ? 'Error report saved on hosting.'
        : 'Error report sent to hosting ($reportId).';
  }

  Future<({Object? hosting, Object device, Future<String> Function() apply})>
      previewRecordRepair({
    required String domain,
    required String uid,
    required Future<Object> Function(Transaction) capture,
    required Future<String> Function(Future<String> Function() apply) runApply,
    bool insertMissingOnly = false,
  }) async {
    final adapter = replica;
    if (adapter is! HttpBusinessReplica) throw StateError('Hosting unavailable');
    final session = await sessionProvider();
    final db = await database.open();
    final branch = await _branch(db);
    final device = await db.transaction(capture);
    final saved = jsonEncode(device);
    final preview = await adapter._exchangeRecord(session, domain, uid, device,
        repair: insertMissingOnly ? 'preview_missing' : 'preview');
    if (insertMissingOnly && (!preview.containsKey('hosting') || preview['hosting'] != null)) {
      throw const FormatException('Bill already exists on hosting');
    }
    final token = preview['repair_token'];
    if (token is! String || token.isEmpty) {
      throw const FormatException('Hosting repair preview is unavailable');
    }

    Future<String> apply() async {
      final current = await sessionProvider();
      if (!AppEnvironment.sameRoute(current, session) ||
          current.tenantUid != session.tenantUid ||
          current.branchUid != session.branchUid ||
          current.deviceUid != session.deviceUid ||
          current.userId != session.userId ||
          current.databaseKey != session.databaseKey) {
        return 'Session changed. Open a fresh preview.';
      }
      if (jsonEncode(await db.transaction(capture)) != saved) {
        return 'This device changed the record. Open a fresh preview.';
      }
      final reply = await adapter._exchangeRecord(session, domain, uid, device,
          repair: insertMissingOnly ? 'insert_missing' : 'apply', repairToken: token);
      final revision = reply['revision'];
      if (reply['status'] != 'repaired' || revision is! int || revision < 1) {
        throw const FormatException('Repair receipt is unavailable');
      }
      final checked = await adapter.verifyRecord(session, domain, uid, device);
      if (checked['status'] != 'match') {
        return 'Hosting saved the repair. The record still needs verification.';
      }
      final reconciled = await db.transaction((txn) async {
        if (jsonEncode(await capture(txn)) != saved) return false;
        final now = DateTime.now().millisecondsSinceEpoch;
        // Retain superseded command history. Other installations' work remains
        // available for review, and older feed revisions cannot undo this repair.
        if (!insertMissingOnly) {
          await txn.update(
            'syn_replica_commands',
            {'deleted_at_ms': now, 'modified_at_ms': now},
            where: "branch_id=? AND installation_uid=? AND aggregate_kind=? "
                "AND aggregate_uid=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
            whereArgs: [branch, adapter.installation, domain, uid],
          );
        }
        if (domain == 'sales_document') {
          await ModuleDomainAdapter.acknowledgeCommand(
            txn,
            branch: branch,
            tenantUid: session.tenantUid!,
            command: {
              'aggregate_kind': domain,
              'aggregate_uid': uid,
              'command_body': jsonEncode({
                'canonical_graph': {'version': 1, 'rows': device},
              }),
            },
          );
        }
        final changed = await txn.rawUpdate(
          'UPDATE syn_replica_identity SET server_revision=max(server_revision,?), '
          'modified_at_ms=? WHERE branch_id=? AND entity_kind=? AND entity_uid=?',
          [revision, now, branch, domain, uid],
        );
        if (changed == 0) {
          await txn.rawInsert(
            'INSERT INTO syn_replica_identity '
            '(branch_id,record_uid,entity_kind,entity_uid,server_revision,modified_at_ms) '
            'VALUES (?,lower(hex(randomblob(16))),?,?,?,?)',
            [branch, domain, uid, revision, now],
          );
        }
        return true;
      });
      if (!reconciled) {
        return 'Hosting saved the repair. This device changed the record again.';
      }
      onDataApplied?.call();
      return 'Verified with hosting';
    }

    return (hosting: preview['hosting'], device: device,
        apply: () => runApply(apply));
  }

  int reconciliationReviews = 0;
  int previousSeriesReviews = 0;
  String get billReviewMessage => previousSeriesReviews > 0
      ? '$reconciliationReviews bill(s) need review. $previousSeriesReviews older or reused bill numbers kept on device.'
      : '$reconciliationReviews bill(s) need hosting review.';

  Future<String> syncRecord({
    Future<void> Function(String)? onAutomaticResult,
    required String domain,
    required String uid,
    required Future<Object> Function(Transaction) capture,
    required bool Function() active,
    required Set<String> enabledDomains,
  }) async {
    final adapter = replica;
    if (adapter is! HttpBusinessReplica || !enabledDomains.contains(domain)) {
      return 'This record is waiting for server support or access.';
    }
    final db = await database.open();
    final branch = await _branch(db);
    final session = await sessionProvider();
    final args = [branch, domain, uid];
    var local = await db.transaction(capture);
    final linked = <String>{
      if (domain == 'sales_document' && local is List)
        for (final entry in local)
          if (entry is Map && entry['table'] == 'fin_payments' &&
              entry['uid_val'] is String)
            entry['uid_val'] as String,
    }..remove(uid);
    final roots = [uid, ...linked];
    final slots = List.filled(roots.length, '?').join(',');
    const identityWhere = 'branch_id=? AND entity_kind=? AND entity_uid=?';
    final commandWhere = 'branch_id=? AND aggregate_kind=? AND aggregate_uid IN ($slots)';
    Future<String?> hold(DatabaseExecutor txn) async {
      final unresolved = await txn.query(
        'syn_replica_commands',
        columns: ['state'],
        where: "$commandWhere AND state!='APPLIED' AND deleted_at_ms IS NULL",
        whereArgs: [branch, domain, ...roots],
      );
      if (unresolved.any((row) => row['state'] != 'PENDING')) {
        return 'This record has changes that need review. Your data is saved.';
      }
      if (unresolved.isNotEmpty) {
        return 'This record is saved and waiting to sync.';
      }
      final legacy = await txn.query(
        'syn_queue',
        columns: ['event_uid'],
        where: "branch_uid=? AND direction='PUSH' AND status!='SYNCED' AND record_uid IN ($slots)",
        whereArgs: [session.branchUid, ...roots],
        limit: 1,
      );
      return legacy.isEmpty ? null : 'An earlier sync entry for this record needs review.';
    }

    while (onAutomaticResult == null && active() &&
        await run(
          active: active,
          push: true,
          enabledDomains: {domain},
          record: (domain: domain, uid: uid),
          relatedUids: linked,
        )) {}
    if (!active()) return 'Sync paused. Your data is saved.';
    final pending = await hold(db);
    if (pending != null) return pending;
    local = await db.transaction(capture);
    var reply = await adapter.verifyRecord(session, domain, uid, local);
    if (!active()) return 'Sync paused. Your data is saved.';
    final remoteRevision = reply['revision'];
    if (reply['status'] != 'match' && remoteRevision is int) {
      final replayed = await _replayMissingRecordCommands(
        db, adapter, session, args, remoteRevision, active,
      );
      if (replayed && active()) {
        reply = await adapter.verifyRecord(session, domain, uid, local);
      }
    }
    if (reply['status'] == 'different' && reply['aggregate'] is Map) {
      final revision = reply['revision'];
      final applied = await db.transaction((txn) async {
        if (!active() ||
            await hold(txn) != null ||
            jsonEncode(await capture(txn)) != jsonEncode(local)) {
          return false;
        }
        final known = await nextCommandRevision(
          txn,
          branch: branch,
          installation: adapter.installation,
          domain: domain,
          aggregate: uid,
        );
        if (revision is! int || revision < known) return false;
        if (revision == known) {
          if (domain != 'sales_document' || revision <= 0) return false;
          final marker = await _beginApply(txn, 'record:$domain', session);
          final changed = await ModuleDomainAdapter.restoreRetirementTimes(
            txn, branch, uid, reply['aggregate'],
          );
          await txn.delete('syn_queue', where: 'event_uid=?', whereArgs: [marker]);
          if (!active()) throw const ReplicaHold('sync_paused');
          return changed;
        }
        final marker = await _beginApply(txn, 'record:$domain', session);
        await adapter.apply(txn, branch, (
          domain: domain,
          aggregateUid: uid,
          revision: revision,
          baseRevision: known,
          sequence: 0,
          branchUid: session.branchUid!,
          tenantUid: session.tenantUid!,
          aggregate: Map<String, Object?>.from(reply['aggregate'] as Map),
        ));
        final updated = await txn.update(
          'syn_replica_identity',
          {
            'server_revision': revision,
            'modified_at_ms': DateTime.now().millisecondsSinceEpoch,
          },
          where: identityWhere,
          whereArgs: args,
        );
        if (updated == 0) {
          await txn.rawInsert(
            'INSERT INTO syn_replica_identity '
            '(branch_id,record_uid,entity_kind,entity_uid,server_revision,modified_at_ms) '
            'VALUES (?,lower(hex(randomblob(16))),?,?,?,?)',
            [...args, revision, DateTime.now().millisecondsSinceEpoch],
          );
        }
        await txn.delete(
          'syn_queue',
          where: 'event_uid=?',
          whereArgs: [marker],
        );
        if (!active()) throw const ReplicaHold('sync_paused');
        return true;
      });
      if (applied) {
        onDataApplied?.call();
        local = await db.transaction(capture);
        reply = await adapter.verifyRecord(session, domain, uid, local);
      }
    }
    if (!active()) return 'Sync paused. Your data is saved.';
    final after = await db.transaction((txn) async {
      final pending = await hold(txn);
      if (pending != null) return pending;
      if (jsonEncode(await capture(txn)) != jsonEncode(local)) {
        return 'This record changed during verification. Check it again.';
      }
      return null;
    });
    if (after != null) return after;
    final formatted = _formatRecordSyncMessage(reply);
    if (onAutomaticResult != null) {
      await onAutomaticResult('${reply['status'] ?? 'error'}');
      return formatted;
    }
    if (reply['status'] == 'match') {
      lastRecordSyncIssue = null;
    } else {
      lastRecordSyncIssue = {
        'aggregate_kind': domain,
        'aggregate_uid': uid,
        'status': '${reply['status'] ?? 'error'}',
        if (reply['reason'] != null) 'reason': '${reply['reason']}',
        if (reply['diff'] is Map) 'diff': reply['diff'],
        'message': formatted,
      };
    }
    return formatted;
  }

  String _formatRecordSyncMessage(Map<String, Object?> reply) {
    final status = reply['status'];
    if (status == 'match') return 'Verified with hosting';
    if (status == 'missing') {
      return 'This record is missing from hosting. Your device copy is saved and can be pushed again safely without duplicates.';
    }
    if (status == 'unverified') {
      final reason = switch (reply['reason']) {
        'missing_source_audit' => 'Hosting has no source audit snapshot for this bill yet.',
        'canonical_check_failed' => 'Hosting canonical rows could not be verified.',
        'comparison_error' => 'Hosting hit a comparison error for this record.',
        _ => 'Hosting could not complete verification.',
      };
      return 'Could not verify this record with hosting. $reason Your data is saved.';
    }
    final parts = <String>[];
    final diff = reply['diff'];
    if (diff is Map) {
      List<String> list(Object? value) => value is List
          ? value.map((e) => '$e').where((e) => e.isNotEmpty).toList()
          : const [];
      final missing = list(diff['missing']);
      final extra = list(diff['extra']);
      final diffs = list(diff['diffs']);
      final counts = list(diff['counts']);
      if (missing.isNotEmpty) {
        parts.add('Missing on device: ${missing.join(', ')}');
      }
      if (extra.isNotEmpty) {
        parts.add('Extra on device: ${extra.join(', ')}');
      }
      if (diffs.isNotEmpty) {
        parts.add('Different fields: ${diffs.join(', ')}');
      }
      if (counts.isNotEmpty) {
        parts.add('Row count mismatch: ${counts.join(', ')}');
      }
    }
    if (parts.isEmpty) {
      return 'Device and hosting differ. Your data is saved and needs review.';
    }
    return 'Device and hosting differ. Your data is saved and needs review.\n\n${parts.join('\n')}';
  }

  // If hosting has an earlier revision, send the same saved commands back
  // through its normal idempotency and authorization checks.
  Future<bool> _replayMissingRecordCommands(
    DatabaseExecutor db,
    HttpBusinessReplica adapter,
    ActivationSession session,
    List<Object> scope,
    int remoteRevision,
    bool Function() active,
  ) async {
    final rows = await db.query(
      'syn_replica_commands',
      where: 'branch_id=? AND aggregate_kind=? AND aggregate_uid=? '
          "AND installation_uid=? AND state='APPLIED' AND deleted_at_ms IS NULL "
          'AND base_revision>=?',
      whereArgs: [...scope, adapter.installation, remoteRevision],
      orderBy: 'base_revision, local_seq',
      limit: 21,
    );
    if (rows.isEmpty || rows.length > 20) return false;
    for (var i = 0; i < rows.length; i++) {
      if (rows[i]['base_revision'] != remoteRevision + i) return false;
    }
    for (final row in rows) {
      if (!active()) return false;
      final receipt = await adapter.push(session, row);
      if (receipt.operation != row['record_uid'] ||
          receipt.hash != row['request_hash'] ||
          receipt.status != 'APPLIED') {
        return false;
      }
    }
    return true;
  }

  Future<bool> run({
    required bool Function() active,
    String? stream,
    required bool push,
    Set<String>? enabledDomains,
    ({String domain, String uid})? record,
    Set<String> relatedUids = const {},
  }) => _transfer(
    active: active,
    stream: stream,
    push: push,
    enabledDomains: enabledDomains,
    record: record,
    relatedUids: relatedUids,
  );
}
