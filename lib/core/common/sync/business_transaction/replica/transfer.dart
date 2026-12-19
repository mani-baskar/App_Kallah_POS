part of '../business_transaction_engine.dart';

/// Drain the outbox and apply scoped peer changes without acknowledging gaps.
extension _ReplicaTransfer on BusinessTransactionEngine {
  Future<bool> _transfer({
    required bool Function() active,
    String? stream,
    required bool push,
    Set<String>? enabledDomains,
    ({String domain, String uid})? record,
    Set<String> relatedUids = const {},
  }) async {
    if ((record == null && relatedUids.isNotEmpty) ||
        (record != null && (!push || stream != null))) {
      throw ArgumentError('Record scope is only supported for push');
    }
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
    final requestedDomains = stream == null || stream == 'general'
        ? adapter.domains
        : adapter.domainsForPage(stream);
    final pageDomains = enabledDomains == null
        ? requestedDomains
        : requestedDomains.intersection(enabledDomains);
    if (pageDomains.isEmpty || !adapter.domains.containsAll(pageDomains)) {
      return false;
    }
    if (push) {
      final roots = [if (record != null) record.uid, ...relatedUids];
      final rootSlots = List.filled(roots.length, '?').join(',');
      final rows = await db.rawQuery(
        'SELECT c.* FROM syn_replica_commands c WHERE c.branch_id=? AND c.installation_uid=? '
        "AND c.state='PENDING' AND c.deleted_at_ms IS NULL "
        'AND (c.next_attempt_ms IS NULL OR c.next_attempt_ms<=?) '
        'AND NOT EXISTS (SELECT 1 FROM syn_replica_commands prior WHERE '
        'prior.branch_id=c.branch_id AND prior.installation_uid=c.installation_uid '
        'AND prior.aggregate_kind=c.aggregate_kind AND prior.aggregate_uid=c.aggregate_uid '
        'AND $_priorRevision '
        "AND prior.state!='APPLIED' AND prior.deleted_at_ms IS NULL) "
        'AND c.aggregate_kind IN (${List.filled(pageDomains.length, '?').join(',')}) '
        '${record == null ? '' : 'AND c.aggregate_kind=? AND c.aggregate_uid IN ($rootSlots) '}'
        'ORDER BY c.local_seq LIMIT ?',
        [
          branch,
          adapter.installation,
          DateTime.now().millisecondsSinceEpoch,
          ...pageDomains,
          if (record != null) ...[record.domain, ...roots],
          BusinessTransactionEngine.batch,
        ],
      );

      // A page of only backed-off records must not starve the next page.
      var deferred = false;
      Future<void> applyReceipt(
        Map<String, Object?> row,
        String operation,
        String hash,
        String status, {
        int? serverRevision,
        String? errorMessage,
      }) async {
        if (operation != row['record_uid'] ||
            hash != row['request_hash'] ||
            !const {'APPLIED', 'CONFLICT', 'REJECTED'}.contains(status)) {
          throw const FormatException('Mismatched command receipt');
        }
        pushed = true;
        await db.transaction((txn) async {
          final updated = await txn.update(
            'syn_replica_commands',
            {'state': status, 'next_attempt_ms': null},
            where:
                "branch_id=? AND installation_uid=? AND record_uid=? "
                "AND request_hash=? AND state='PENDING'",
            whereArgs: [branch, adapter.installation, operation, hash],
          );
          if (updated == 1 && status == 'APPLIED') {
            if (operation.startsWith('legacy-import-')) {
              await txn.rawUpdate(
                "UPDATE syn_queue SET status='SYNCED' WHERE branch_uid=? "
                "AND device_uid=? AND direction='PUSH' AND status='PENDING' "
                "AND json_valid(changes_json) "
                "AND json_extract(changes_json,'\$.replica_operation_uid')=?",
                [session.branchUid, session.deviceUid, operation],
              );
            }
            final rev =
                serverRevision ?? (((row['base_revision'] as int?) ?? 0) + 1);
            await txn.rawInsert(
              'INSERT INTO syn_replica_identity '
              '(branch_id,record_uid,entity_kind,entity_uid,server_revision,modified_at_ms) '
              'VALUES (?,lower(hex(randomblob(16))),?,?,?,?) '
              'ON CONFLICT(branch_id,entity_kind,entity_uid) DO UPDATE SET '
              'server_revision=CASE WHEN excluded.server_revision>server_revision '
              'THEN excluded.server_revision ELSE server_revision END, '
              'modified_at_ms=excluded.modified_at_ms',
              [
                branch,
                row['aggregate_kind'],
                row['aggregate_uid'],
                rev,
                DateTime.now().millisecondsSinceEpoch,
              ],
            );
            await ModuleDomainAdapter.acknowledgeCommand(
              txn,
              branch: branch,
              tenantUid: session.tenantUid!,
              command: row,
            );
          }
        });
        if (status == 'APPLIED') {
          await _clearCommandDiagnostics(db, [operation]);
          onDataApplied?.call();
        } else {
          await _recordCommandDiagnostic(
            db,
            recordUid: operation,
            code: status,
            message: (errorMessage != null && errorMessage.trim().isNotEmpty)
                ? errorMessage.trim()
                : (status == 'CONFLICT'
                      ? 'Another device updated this record on hosting first. Choose "Use Hosting" or "Force Sync Mine".'
                      : 'Hosting rejected this update (validation or permission rule). Choose "Use Hosting" to clear it or send an error report.'),
          );
        }
      }

      Future<void> pushSingleRow(Map<String, Object?> row) async {
        var commandRow = row;
        late CommandReceipt receipt;
        const seqSteps = <int>[1, 2, 5, 10, 25, 100];
        var seqAttempt = 0;
        while (true) {
          try {
            receipt = await adapter.push(session, commandRow);
            break;
          } on BackendHttpError catch (error) {
            final isSeqCollision =
                error.status == 409 &&
                error.code == 'IDEMPOTENCY_CONFLICT' &&
                (error.message?.contains('Installation sequence reused') ??
                    false);
            if (isSeqCollision && seqAttempt < seqSteps.length && active()) {
              final step = seqSteps[seqAttempt++];
              final currentSeq = (commandRow['local_seq'] as int?) ?? 0;
              commandRow = await db.transaction((txn) async {
                final maxRow = (await txn.rawQuery(
                  'SELECT COALESCE(MAX(local_seq),0) AS m FROM syn_replica_commands '
                  'WHERE branch_id=? AND installation_uid=?',
                  [branch, adapter.installation],
                )).single;
                final maxSeq = (maxRow['m'] as int?) ?? 0;
                final nextSeq =
                    (maxSeq >= currentSeq ? maxSeq : currentSeq) + step;
                await txn.update(
                  'syn_replica_commands',
                  {'local_seq': nextSeq},
                  where:
                      "branch_id=? AND installation_uid=? AND record_uid=? AND state='PENDING'",
                  whereArgs: [branch, adapter.installation, row['record_uid']],
                );
                return <String, Object?>{...commandRow, 'local_seq': nextSeq};
              });
              continue;
            }
            // OneDrive-style non-blocking outbox: quarantine ONLY this command
            // with exponential backoff when a command-scoped 400/403/409 occurs,
            // so independent bills/customers/products continue syncing cleanly.
            final isCommandScopedError =
                record == null &&
                (error.status == 400 ||
                    error.status == 403 ||
                    error.status == 409 || error.status == 413 || error.status == 422);
            if (isCommandScopedError && active()) {
              deferred = true;
              await _recordCommandDiagnostic(
                db,
                recordUid: '${row['record_uid']}',
                code: error.code ?? 'HTTP_${error.status}',
                message: (error.message != null && error.message!.isNotEmpty)
                    ? error.message!
                    : 'Hosting declined this change (HTTP ${error.status}).',
                branch: branch,
                installation: adapter.installation,
                scheduleBackoff: true,
              );
              return;
            }
            rethrow;
          }
        }
        if (!active()) return;
        await applyReceipt(
          commandRow,
          receipt.operation,
          receipt.hash,
          receipt.status,
        );
      }

      if (adapter is HttpBusinessReplica &&
          record == null &&
          rows.length > 1) {
        // Fast batch push with partial_receipts: one HTTP round trip for all
        // queued commands; any failing command returns a HOLD receipt without
        // blocking independent siblings.
        try {
          final receipts = await adapter.pushBatch(session, rows);
          if (!active()) return false;
          final byOp = <String, Map<String, Object?>>{
            for (final r in rows) '${r['record_uid']}': r,
          };
          for (final rec in receipts) {
            if (!active()) return false;
            final row = byOp[rec.operation];
            if (row == null || rec.hash != row['request_hash']) {
              throw const FormatException('Unverified command receipt');
            }
            if (rec.status == 'HOLD') {
              deferred = true;
              final isSeqCollision =
                  rec.httpStatus == 409 &&
                  rec.errorCode == 'IDEMPOTENCY_CONFLICT' &&
                  (rec.errorMessage?.contains('Installation sequence reused') ??
                      false);
              if (isSeqCollision) {
                await pushSingleRow(row);
              } else {
                await _recordCommandDiagnostic(
                  db,
                  recordUid: rec.operation,
                  code: rec.errorCode ?? 'HTTP_${rec.httpStatus ?? 409}',
                  message:
                      (rec.errorMessage != null && rec.errorMessage!.isNotEmpty)
                      ? rec.errorMessage!
                      : 'Hosting could not apply this record right now.',
                  branch: branch,
                  installation: adapter.installation,
                  scheduleBackoff: true,
                );
              }
              continue;
            }
            await applyReceipt(
              row,
              rec.operation,
              rec.hash,
              rec.status,
              serverRevision: rec.serverRevision,
              errorMessage: rec.errorMessage,
            );
          }
        } on BackendHttpError catch (error) {
          // Older servers without partial_receipts support may reject the batch
          // with 400/403/409 — fall back gracefully to isolated per-row push.
          if (error.status == 400 ||
              error.status == 403 ||
              error.status == 409 || error.status == 413 || error.status == 422) {
            for (final row in rows) {
              if (!active()) return false;
              await pushSingleRow(row);
            }
          } else {
            rethrow;
          }
        }
      } else {
        for (final row in rows) {
          if (!active()) return false;
          await pushSingleRow(row);
        }
      }
      if (active() && adapter is HttpBusinessReplica &&
          (_lastReport == null || DateTime.now().difference(_lastReport!) >= const Duration(minutes: 5))) {
        final held = await db.query('syn_replica_commands',
          columns: ['aggregate_kind','aggregate_uid'],
          where: "branch_id=? AND installation_uid=? AND deleted_at_ms IS NULL AND "
              "(state IN ('CONFLICT','REJECTED') OR (state='PENDING' AND next_attempt_ms IS NOT NULL))",
          whereArgs: [branch,adapter.installation], orderBy: 'modified_at_ms DESC', limit: 1);
        if (held.isNotEmpty) {
          await _reportHeld(session, held.first['aggregate_kind'] as String,
              held.first['aggregate_uid'] as String, 'push_hold');
        }
      }
      if (deferred && rows.length == BusinessTransactionEngine.batch) pushed = true;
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
          snapshot.domains.isEmpty ||
          !pageDomains.containsAll(snapshot.domains)) {
        throw const FormatException('Snapshot scope or sequence mismatch');
      }
      await db.transaction((txn) async {
        final unsettled = await txn.query(
          'syn_replica_commands',
          columns: ['record_uid'],
          where: "branch_id=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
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
        if ((snapshot.changes == null && unsettled.isNotEmpty) ||
            legacy.isNotEmpty) {
          throw const ReplicaHold('snapshot_blocked_by_local_work');
        }
      });

      // Itemized recovery checks each proposal below. An unrelated offline
      // command must not stop fresh records from other devices being readable.
      // Never acknowledge a recovery image with gaps.
      final oldEpoch = await db.query(
        'syn_replica_checkpoints',
        columns: ['record_uid'],
        where: 'branch_id=? AND installation_uid=? AND epoch<>?',
        whereArgs: [branch, adapter.installation, snapshot.epoch],
        limit: 1,
      );
      final changes = snapshot.changes;
      if (changes != null) {
        var appliedAny = false;
        var remaining = List<ReplicaChange>.of(changes);
        final held = <String, String>{};
        var progress = true;
        var passes = 0;
        while (remaining.isNotEmpty && progress && active() && passes++ < 8) {
          progress = false;
          final deferred = <ReplicaChange>[];
          for (final change in remaining) {
            if (!active()) return false;
            try {
              final changed = await db.transaction<bool>((txn) async {
                final work = await txn.query(
                  'syn_replica_commands',
                  columns: ['record_uid'],
                  where: "branch_id=? AND aggregate_kind=? AND aggregate_uid=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
                  whereArgs: [branch, change.domain, change.aggregateUid],
                  limit: 1,
                );
                final identity = (await txn.query(
                  'syn_replica_identity',
                  columns: ['server_revision'],
                  where: 'branch_id=? AND entity_kind=? AND entity_uid=?',
                  whereArgs: [branch, change.domain, change.aggregateUid],
                )).firstOrNull;
                if (oldEpoch.isEmpty &&
                    (identity?['server_revision'] as int? ?? 0) >=
                        change.revision)
                  return false;
                // A local edit only blocks a newer incoming version. The
                // already-applied base is safe to skip without touching it.
                if (work.isNotEmpty) {
                  throw const ReplicaHold('unresolved_proposal');
                }
                final marker = await _beginApply(txn, stream, session);
                await adapter.apply(txn, branch, change);
                if (!active()) throw StateError('Recovery paused');
                await txn.rawInsert(
                  'INSERT INTO syn_replica_identity (branch_id,record_uid,entity_kind,entity_uid,server_revision,modified_at_ms) '
                  'VALUES (?,lower(hex(randomblob(16))),?,?,?,?) ON CONFLICT(branch_id,entity_kind,entity_uid) '
                  'DO UPDATE SET server_revision=excluded.server_revision,modified_at_ms=excluded.modified_at_ms',
                  [
                    branch,
                    change.domain,
                    change.aggregateUid,
                    change.revision,
                    DateTime.now().millisecondsSinceEpoch,
                  ],
                );
                await txn.delete(
                  'syn_queue',
                  where: 'event_uid=?',
                  whereArgs: [marker],
                );
                return true;
              });
              appliedAny = appliedAny || changed;
              progress = true;
            } on DatabaseException {
              held[change.domain] = 'invalid_projection';
              deferred.add(change);
            } on TypeError {
              held[change.domain] = 'invalid_record_type';
              deferred.add(change);
            } on FormatException {
              held[change.domain] = 'unsupported_projection';
              deferred.add(change);
            } on ReplicaHold catch (error) {
              held[change.domain] = error.reason;
              deferred.add(change);
            } on StateError catch (error) {
              final detail = error.message.trim();
              developer.log(
                'Snapshot hold [${change.domain} ${change.aggregateUid}]: $detail',
                name: 'Kallah.SyncEngine',
              );
              final shortDetail = detail.length > 80
                  ? detail.substring(0, 80)
                  : detail;
              held[change.domain] = shortDetail.isEmpty
                  ? 'dependency_or_fact_conflict'
                  : 'dependency_or_fact_conflict($shortDetail)';
              deferred.add(change);
            }
          }
          remaining = deferred;
        }
        if (appliedAny) onDataApplied?.call();
        if (!active()) return false;
        if (remaining.isNotEmpty) {
          await _reportHeld(session, remaining.first.domain, remaining.first.aggregateUid, 'pull_hold');
          final domains = remaining.map((c) => c.domain).toSet().toList()
            ..sort();
          throw ReplicaHold(
            'snapshot_incomplete:${domains.map((d) => '$d=${held[d]}').join(',')}',
          );
        }
      }
      await db.transaction((txn) async {
        final unsettled = await txn.query(
          'syn_replica_commands',
          columns: ['record_uid'],
          where: "branch_id=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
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
        if ((snapshot.changes == null && unsettled.isNotEmpty) ||
            legacy.isNotEmpty) {
          throw const ReplicaHold('snapshot_blocked_by_local_work');
        }
        final marker = await _beginApply(txn, stream, session);
        if (snapshot.changes == null) await snapshot.apply(txn, branch);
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
      onDataApplied?.call();
      return active();
    }

    if ((stored?['snapshot_uid'] == null && adapter is SnapshotRecovery) ||
        (stored != null && stored['epoch'] != adapter.epoch))
      return recover();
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
          page.changes.length > BusinessTransactionEngine.maxChanges ||
          (page.more && page.changes.isEmpty)) {
        throw const FormatException('Invalid replica page');
      }
      if (page.changes.isEmpty) {
        final scanned = adapter is HttpBusinessReplica
            ? adapter.lastScannedThrough
            : null;
        if (scanned != null && scanned > cursor && !page.more) {
          final now = DateTime.now().millisecondsSinceEpoch;
          await db.transaction((txn) async {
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
                  scanned,
                  now,
                ],
              );
            } else {
              await txn.update(
                'syn_replica_checkpoints',
                {
                  'confirmed_ms': null,
                  'applied_seq': scanned,
                  'modified_at_ms': now,
                },
                where: '$where AND epoch=? AND applied_seq=?',
                whereArgs: [...keys, adapter.epoch, cursor],
              );
            }
          });
          cursor = scanned;
          if (active()) await confirm(cursor);
        }
        return pushed;
      }
      late final int next;
      try {
        next = await db.transaction((txn) async {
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
              where: "branch_id=? AND aggregate_kind=? AND aggregate_uid=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
              whereArgs: identityArgs,
              limit: 1,
            );
            if (proposals.isNotEmpty) {
              throw const ReplicaHold('unresolved_proposal');
            }
            try {
              await adapter.apply(txn, branch, change);
            } on StateError {
              // Roll back this page and retry through the signed itemized
              // snapshot. A bad fact must not strand independent peer bills.
              if (adapter is SnapshotRecovery && active()) {
                throw const ReplicaHold('dependency_or_fact_conflict');
              }
              rethrow;
            }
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
                {
                  'server_revision': change.revision,
                  'modified_at_ms': modified,
                },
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
      } catch (error) {
        if (adapter is SnapshotRecovery &&
            (error is DatabaseException ||
                error is ReplicaHold ||
                error is TypeError || error is FormatException))
          return recover();
        rethrow;
      }
      cursor = next;
      if (!active()) return false;
      onDataApplied?.call();
      await confirm(cursor);
      return page.more || pushed;
    }
    return false;
  }
}
