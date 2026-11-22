import 'package:sqflite_common/sqlite_api.dart';

import '../../../../activation/secure_device_store.dart';
import '../../../database/app_database.dart';
import '../infrastructure/infrastructure_engine.dart';
import '../sync_policy.dart';

/// Implemented by a negotiated domain adapter. It owns installation proof,
/// canonical hashes, field/parent validation, and domain-specific SQL. No
/// adapter is registered for the published probe-only v1 API.
abstract interface class BusinessReplica {
  String get installation;
  String get epoch;
  int get filterVersion;
  Set<String> get domains;
  Set<String> domainsForPage(String page);
  Future<CommandReceipt> push(
    ActivationSession session,
    Map<String, Object?> command,
  );
  Future<ChangePage> pull(ActivationSession session, String stream, int after);
  Future<void> apply(Transaction txn, int branch, ReplicaChange change);
  Future<void> acknowledge(
    ActivationSession session,
    String stream,
    int sequence,
  );
}

class ReplicaHold implements Exception {
  const ReplicaHold(this.reason);
  final String reason;
}

typedef AggregateApplier = Future<void> Function(
  Transaction txn,
  int branch,
  ReplicaChange change,
);

/// The signed snapshot format and trust key are negotiated separately.
abstract interface class SnapshotRecovery {
  Future<VerifiedSnapshot> loadSnapshot(
    ActivationSession session,
    String stream,
  );
}

typedef VerifiedSnapshot = ({
  String uid,
  String installation,
  String tenant,
  String branch,
  String epoch,
  String stream,
  int filterVersion,
  int sequence,
  Set<String> domains,
  Future<void> Function(Transaction txn, int branch) apply,
});

/// Draft v2 wire adapter. Construct only with jointly negotiated domain
/// codecs, page dependencies, installation proof, epoch and filter revision.
class HttpBusinessReplica implements BusinessReplica, SnapshotRecovery {
  HttpBusinessReplica({
    required this.transport,
    required this.proof,
    required this.installation,
    required this.epoch,
    required this.filterVersion,
    required this.appliers,
    required this.pages,
    required this.byteLimit,
    required this.verifySnapshot,
  });
  // The verifier authenticates the manifest, lengths and digests of every
  // bounded part before returning a local apply callback. Only domain-owned
  // projections and explicit tombstones may be applied inside that callback.
  final Future<VerifiedSnapshot> Function(
    Map<String, Object?> manifest,
    ActivationSession session,
    String stream,
    BackendTransport transport,
    InstallationProof proof,
  )
  verifySnapshot;

  @override
  Future<VerifiedSnapshot> loadSnapshot(
    ActivationSession session,
    String stream,
  ) async {
    final manifest = await transport.exchange(
      session,
      'GET',
      '/api/v1/sync/v2/snapshot',
      query: {
        ..._scope(session),
        'stream': stream,
        'filter_version': '$filterVersion',
      },
      proof: proof,
      maxBytes: byteLimit,
    );
    _verifyScope(session, manifest);
    return verifySnapshot(manifest, session, stream, transport, proof);
  }

  final BackendTransport transport;
  final InstallationProof proof;
  final Map<String, AggregateApplier> appliers;
  final Map<String, Set<String>> pages;
  final int byteLimit;
  @override
  final String installation, epoch;
  @override
  final int filterVersion;
  @override
  Set<String> get domains => appliers.keys.toSet();
  @override
  Set<String> domainsForPage(String page) => pages[page] ?? const {};

  Map<String, String> _scope(ActivationSession session) => {
    'installation_uid': installation,
    'tenant_uid': session.tenantUid!,
    'branch_uid': session.branchUid!,
    'device_uid': session.deviceUid!,
    'epoch': epoch,
  };
  void _verifyScope(ActivationSession session, Map<String, Object?> data) {
    if (_scope(session).entries
        .any((entry) => data[entry.key] != entry.value)) {
      throw const FormatException('Replica response scope mismatch');
    }
  }

  @override
  Future<CommandReceipt> push(
    ActivationSession session,
    Map<String, Object?> row,
  ) async {
    if (!appliers.containsKey(row['aggregate_kind']) ||
        row['installation_uid'] != installation) {
      throw StateError('Unregistered outbound aggregate');
    }
    final data = await transport.exchange(
      session,
      'POST',
      '/api/v1/sync/v2/commands',
      payload: {
        ..._scope(session),
        'commands': [
          {
            'operation_uid': row['record_uid'],
            'installation_sequence': row['local_seq'],
            for (final key in [
              'aggregate_kind',
              'aggregate_uid',
              'base_revision',
              'actor_uid',
              'function_key',
              'policy_revision',
              'command_body',
              'request_hash',
            ])
              key: row[key],
          },
        ],
      },
      proof: proof,
      maxBytes: byteLimit,
    );
    _verifyScope(session, data);
    final result = (data['receipts'] as List).single as Map;
    return (
      operation: result['operation_uid'] as String,
      hash: result['request_hash'] as String,
      status: result['status'] as String,
    );
  }

  @override
  Future<ChangePage> pull(
    ActivationSession session,
    String stream,
    int after,
  ) async {
    final data = await transport.exchange(
      session,
      'GET',
      '/api/v1/sync/v2/changes',
      query: {
        ..._scope(session),
        'stream': stream,
        'filter_version': '$filterVersion',
        'after': '$after',
        'limit': '${BusinessTransactionEngine.maxChanges}',
      },
      proof: proof,
      maxBytes: byteLimit,
    );
    _verifyScope(session, data);
    if (data['filter_version'] != filterVersion ||
        data['changes'] is! List ||
        (data['changes'] as List).length >
            BusinessTransactionEngine.maxChanges) {
      throw const FormatException('Unsupported changes page');
    }
    return (
      epoch: data['epoch'] as String,
      stream: data['stream'] as String,
      after: data['after'] as int,
      more: data['more'] as bool,
      changes: [
        for (final item in data['changes'] as List)
          (
            sequence: item['sequence'] as int,
            domain: item['aggregate_kind'] as String,
            aggregateUid: item['aggregate_uid'] as String,
            baseRevision: item['base_revision'] as int,
            revision: item['revision'] as int,
            branchUid: item['branch_uid'] as String,
            tenantUid: item['tenant_uid'] as String,
            aggregate: Map<String, Object?>.from(item['aggregate'] as Map),
          ),
      ],
    );
  }

  @override
  Future<void> apply(Transaction txn, int branch, ReplicaChange change) =>
      appliers[change.domain]!(txn, branch, change);

  @override
  Future<void> acknowledge(
    ActivationSession session,
    String stream,
    int sequence,
  ) async {
    final data = await transport.exchange(
      session,
      'POST',
      '/api/v1/sync/v2/checkpoints',
      payload: {
        ..._scope(session),
        'stream': stream,
        'filter_version': filterVersion,
        'applied_seq': sequence,
      },
      proof: proof,
    );
    _verifyScope(session, data);
    if (data['stream'] != stream ||
        data['filter_version'] != filterVersion ||
        data['applied_seq'] != sequence) {
      throw const FormatException('Checkpoint acknowledgement mismatch');
    }
  }
}

/// Domain-owned local writer. Its canonical command includes parent UIDs,
/// ordered child edits and tombstones, actor, function, policy, and base
/// revision. The same operation UID and SHA-256 must survive every retry.
abstract interface class LocalBusinessCommand {
  String get operation;
  String get domain;
  String get aggregate;
  String get installation;
  String get actor;
  String get policyRevision;
  String get function;
  String get canonicalBody;
  String get sha256;
  int get baseRevision;
  Future<void> requirePermission(Transaction txn, int branch);
  Future<void> writeAggregateAndAudit(Transaction txn, int branch);
}

typedef CommandReceipt = ({String operation, String hash, String status});
typedef ReplicaChange = ({
  int sequence,
  String domain,
  String branchUid,
  String tenantUid,
  String aggregateUid,
  int baseRevision,
  int revision,
  Map<String, Object?> aggregate,
});
typedef ChangePage = ({
  String epoch,
  String stream,
  int after,
  List<ReplicaChange> changes,
  bool more,
});

class BusinessTransactionEngine {
  BusinessTransactionEngine(
    this.database,
    this.sessionProvider, {
    this.replica,
    this.writeLeases,
  });
  final AppDatabase database;
  final Future<ActivationSession> Function() sessionProvider;
  final BusinessReplica? replica;
  final WriteLeaseAuthority? writeLeases;
  static const batch = 10;
  static const maxChanges = 50;

  bool get compatible => replica?.domains.isNotEmpty == true;

  // A module with an approved command adapter can save while offline. The
  // domain checks its signed write lease and business invariants in this
  // transaction and uses the supplied branch for all parent resolution.
  Future<void> commit(LocalBusinessCommand command) async {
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
    await database.transaction((txn) async {
      final branch = await _branch(txn);
      final authority = writeLeases;
      if (authority == null || authority.installation != command.installation) {
        throw StateError('Verified write lease required');
      }
      final stored = (await txn.query(
        'sys_policy_leases',
        columns: ['signed_envelope'],
        where: "branch_id=? AND installation_uid=? AND actor_uid=? AND purpose='business_write' AND deleted_at_ms IS NULL",
        whereArgs: [branch, command.installation, command.actor],
      )).single;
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
      final next = (await txn.rawQuery(
        'SELECT COALESCE(MAX(local_seq),0)+1 AS seq FROM syn_replica_commands '
        'WHERE branch_id=? AND installation_uid=?',
        [branch, command.installation],
      )).single['seq'];
      await command.writeAggregateAndAudit(txn, branch);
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
    });
  }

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

  Future<bool> run({
    required bool Function() active,
    String? stream,
    required bool push,
  }) async {
    final adapter = replica;
    if (!active() || adapter == null || !compatible) return false;
    final session = await sessionProvider();
    if (session.accessToken?.isNotEmpty != true ||
        session.deviceUid != database.deviceId?.toString() ||
        session.tenantUid != database.tenantUid ||
        session.branchUid != database.branchUid ||
        !session.expiresAt.isAfter(DateTime.now())) {
      throw const ReplicaHold('scope_denied');
    }
    final db = await database.open();
    final branch = await _branch(db);
    var pushed = false;
    final pageDomains = stream == null || stream == 'general'
        ? adapter.domains
        : adapter.domainsForPage(stream);
    if (pageDomains.isEmpty || !adapter.domains.containsAll(pageDomains)) {
      return false;
    }
    if (push) {
      final rows = await db.rawQuery(
        'SELECT c.* FROM syn_replica_commands c WHERE c.branch_id=? AND c.installation_uid=? '
        "AND c.state='PENDING' AND c.deleted_at_ms IS NULL "
        'AND (c.next_attempt_ms IS NULL OR c.next_attempt_ms<=?) '
        'AND NOT EXISTS (SELECT 1 FROM syn_replica_commands prior WHERE '
        'prior.branch_id=c.branch_id AND prior.installation_uid=c.installation_uid '
        'AND prior.aggregate_kind=c.aggregate_kind AND prior.aggregate_uid=c.aggregate_uid '
        "AND prior.local_seq<c.local_seq AND prior.state!='APPLIED') "
        'AND c.aggregate_kind IN (${List.filled(pageDomains.length, '?').join(',')}) '
        'ORDER BY c.local_seq LIMIT ?',
        [
          branch,
          adapter.installation,
          DateTime.now().millisecondsSinceEpoch,
          ...pageDomains,
          batch,
        ],
      );
      for (final row in rows) {
        if (!active()) return false;
        final receipt = await adapter.push(session, row);
        if (!active()) return false;
        if (receipt.operation != row['record_uid'] ||
            receipt.hash != row['request_hash'] ||
            !const {
              'APPLIED',
              'CONFLICT',
              'REJECTED',
            }.contains(receipt.status)) {
          throw const FormatException('Mismatched command receipt');
        }
        pushed = true;
        await db.update(
          'syn_replica_commands',
          {'state': receipt.status},
          where: "branch_id=? AND installation_uid=? AND record_uid=? AND request_hash=? AND state='PENDING'",
          whereArgs: [
            branch,
            adapter.installation,
            receipt.operation,
            receipt.hash,
          ],
        );
      }
    }
    if (stream == null || !active()) return pushed && active();
    const where =
        'branch_id=? AND installation_uid=? AND stream_key=? AND filter_version=?';
    final keys = [branch, adapter.installation, stream, adapter.filterVersion];
    final stored = (await db.query(
      'syn_replica_checkpoints',
      where: where,
      whereArgs: keys,
    )).firstOrNull;
    var cursor = stored?['applied_seq'] as int? ?? 0;
    Future<void> confirm(int sequence) async {
      if (!active()) return;
      await adapter.acknowledge(session, stream, sequence);
      if (active()) {
        await db.update(
          'syn_replica_checkpoints',
          {'confirmed_ms': DateTime.now().millisecondsSinceEpoch},
          where: '$where AND epoch=? AND applied_seq=?',
          whereArgs: [...keys, adapter.epoch, sequence],
        );
      }
    }

    Future<bool> recover() async {
      if (adapter is! SnapshotRecovery) {
        throw const ReplicaHold('snapshot_required');
      }
      final snapshot = await (adapter as SnapshotRecovery).loadSnapshot(
        session,
        stream,
      );
      if (!active()) return false;
      if (snapshot.uid.isEmpty ||
          snapshot.installation != adapter.installation ||
          snapshot.tenant != session.tenantUid ||
          snapshot.branch != session.branchUid ||
          snapshot.epoch != adapter.epoch ||
          snapshot.stream != stream ||
          snapshot.filterVersion != adapter.filterVersion ||
          snapshot.sequence < 0 ||
          (stored?['epoch'] == adapter.epoch && snapshot.sequence < cursor) ||
          !snapshot.domains.containsAll(pageDomains) ||
          !pageDomains.containsAll(snapshot.domains)) {
        throw const FormatException('Snapshot scope or sequence mismatch');
      }
      await db.transaction((txn) async {
        final unsettled = await txn.query(
          'syn_replica_commands',
          columns: ['record_uid'],
          where: "branch_id=? AND state!='APPLIED'",
          whereArgs: [branch],
          limit: 1,
        );
        final legacy = await txn.query(
          'syn_queue',
          columns: ['id'],
          where: "branch_uid=? AND direction='PUSH' AND status!='SYNCED'",
          whereArgs: [session.branchUid],
          limit: 1,
        );
        if (unsettled.isNotEmpty || legacy.isNotEmpty) {
          throw const ReplicaHold('snapshot_blocked_by_local_work');
        }
        final marker = await _beginApply(txn, stream, session);
        await snapshot.apply(txn, branch);
        if (!active()) throw StateError('Recovery paused');
        await txn.delete(
          'syn_queue',
          where: 'event_uid=?',
          whereArgs: [marker],
        );
        await txn.rawInsert(
          'INSERT INTO syn_replica_checkpoints '
          '(branch_id,record_uid,installation_uid,stream_key,filter_version,epoch,applied_seq,snapshot_uid,modified_at_ms) '
          'VALUES (?,lower(hex(randomblob(16))),?,?,?,?,?,?,?) ON CONFLICT(branch_id,installation_uid,stream_key,filter_version) '
          'DO UPDATE SET epoch=excluded.epoch,applied_seq=excluded.applied_seq,snapshot_uid=excluded.snapshot_uid,'
          'modified_at_ms=excluded.modified_at_ms,confirmed_ms=NULL',
          [
            ...keys,
            snapshot.epoch,
            snapshot.sequence,
            snapshot.uid,
            DateTime.now().millisecondsSinceEpoch,
          ],
        );
      });
      await confirm(snapshot.sequence);
      return active();
    }

    if (stored != null && stored['epoch'] != adapter.epoch) return recover();
    if (cursor > 0 && stored?['confirmed_ms'] == null) await confirm(cursor);
    if (active()) {
      late final ChangePage page;
      try {
        page = await adapter.pull(session, stream, cursor);
      } on BackendHttpError catch (error) {
        if (error.status == 410 && active()) return recover();
        rethrow;
      }
      if (!active()) return false;
      if (page.epoch != adapter.epoch ||
          page.stream != stream ||
          page.after != cursor ||
          page.changes.length > maxChanges ||
          (page.more && page.changes.isEmpty)) {
        throw const FormatException('Invalid replica page');
      }
      if (page.changes.isEmpty) return pushed;
      final next = await db.transaction((txn) async {
        var seq = cursor;
        final marker = await _beginApply(txn, stream, session);
        for (final change in page.changes) {
          if (change.sequence <= seq ||
              change.branchUid != session.branchUid ||
              change.tenantUid != session.tenantUid ||
              !pageDomains.contains(change.domain)) {
            throw const FormatException('Invalid scoped aggregate');
          }
          seq = change.sequence;
          if (change.aggregateUid.isEmpty ||
              change.aggregateUid.length > 128 ||
              change.baseRevision < 0 ||
              change.revision <= change.baseRevision) {
            throw const FormatException('Invalid aggregate revision');
          }
          const identityWhere =
              'branch_id=? AND entity_kind=? AND entity_uid=?';
          final identityArgs = [branch, change.domain, change.aggregateUid];
          final identity = (await txn.query(
            'syn_replica_identity',
            where: identityWhere,
            whereArgs: identityArgs,
          )).firstOrNull;
          final known = identity?['server_revision'] as int? ?? 0;
          if (change.revision <= known) {
            continue; // Already applied via another stream.
          }
          if (known != change.baseRevision) {
            throw const ReplicaHold('missing_predecessor');
          }
          final proposals = await txn.query(
            'syn_replica_commands',
            columns: ['record_uid'],
            where: "branch_id=? AND aggregate_kind=? AND aggregate_uid=? AND state IN ('PENDING','CONFLICT','REJECTED')",
            whereArgs: identityArgs,
            limit: 1,
          );
          if (proposals.isNotEmpty) {
            throw const ReplicaHold('unresolved_proposal');
          }
          await adapter.apply(txn, branch, change);
          final modified = DateTime.now().millisecondsSinceEpoch;
          if (identity == null) {
            await txn.rawInsert(
              'INSERT INTO syn_replica_identity '
              '(branch_id,record_uid,entity_kind,entity_uid,server_revision,modified_at_ms) '
              'VALUES (?,lower(hex(randomblob(16))),?,?,?,?)',
              [...identityArgs, change.revision, modified],
            );
          } else {
            await txn.update(
              'syn_replica_identity',
              {'server_revision': change.revision, 'modified_at_ms': modified},
              where: identityWhere,
              whereArgs: identityArgs,
            );
          }
        }
        if (!active()) throw StateError('Replication paused');
        await txn.delete(
          'syn_queue',
          where: 'event_uid=?',
          whereArgs: [marker],
        );
        final values = {
          'confirmed_ms': null,
          'applied_seq': seq,
          'modified_at_ms': DateTime.now().millisecondsSinceEpoch,
        };
        if (cursor == 0 && stored == null) {
          await txn.rawInsert(
            'INSERT INTO syn_replica_checkpoints '
            '(branch_id, record_uid, installation_uid, stream_key, filter_version, epoch, applied_seq, modified_at_ms) '
            'VALUES (?,lower(hex(randomblob(16))),?,?,?,?,?,?)',
            [
              branch,
              adapter.installation,
              stream,
              adapter.filterVersion,
              adapter.epoch,
              seq,
              values['modified_at_ms'],
            ],
          );
        } else if (await txn.update(
              'syn_replica_checkpoints',
              values,
              where: '$where AND epoch=? AND applied_seq=?',
              whereArgs: [...keys, adapter.epoch, cursor],
            ) !=
            1) {
          throw StateError('Checkpoint changed during pull');
        }
        return seq;
      });
      cursor = next;
      if (!active()) return false;
      await confirm(cursor);
      return page.more || pushed;
    }
    return false;
  }
}
