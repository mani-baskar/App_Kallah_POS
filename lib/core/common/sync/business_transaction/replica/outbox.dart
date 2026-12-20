part of '../business_transaction_engine.dart';

// Use the same order as nextCommandRevision for wake-up and dispatch.
// A held edit still blocks this record until explicitly reconciled.
const _priorRevision =
    "(prior.state!='PENDING' OR prior.base_revision<c.base_revision OR "
    '(prior.base_revision=c.base_revision AND prior.local_seq<c.local_seq))';

/// Local queue diagnostics, scheduled retries and conflict decisions.
mixin _Outbox {
  AppDatabase get database;
  void Function()? get onDataApplied;
  BusinessReplica? get replica;
  Future<int> _branch(DatabaseExecutor db);

  static const _diagScopeType = 'APP';
  static const _diagScopeUid = 'local:sync';
  static const _diagSettingKey = 'sync.command_diagnostics.v1';
  static const _diagSettingUid = 'local:sync:command_diagnostics.v1';
  static const _holdBackoffSeconds = <int>[5, 10, 20, 40, 60];

  Future<Map<String, Map<String, Object?>>> _loadCommandDiagnostics(
    DatabaseExecutor db,
  ) async {
    try {
      final rows = await db.query(
        'app_settings',
        columns: ['value_json'],
        where:
            'scope_type=? AND scope_uid=? AND setting_key=? AND deleted_at_ms IS NULL',
        whereArgs: [_diagScopeType, _diagScopeUid, _diagSettingKey],
        limit: 1,
      );
      if (rows.isEmpty) return <String, Map<String, Object?>>{};
      final decoded = jsonDecode('${rows.single['value_json']}');
      if (decoded is! Map) return <String, Map<String, Object?>>{};
      final result = <String, Map<String, Object?>>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map) {
          result['${entry.key}'] = Map<String, Object?>.from(
            entry.value as Map,
          );
        }
      }
      return result;
    } catch (_) {
      return <String, Map<String, Object?>>{};
    }
  }

  Future<void> _saveCommandDiagnostics(
    Database db,
    Map<String, Map<String, Object?>> map,
  ) async {
    try {
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      final encoded = jsonEncode(map);
      await db.transaction((txn) async {
        final marker =
            (await txn.rawQuery('SELECT lower(hex(randomblob(16))) AS uid'))
                .single['uid'] as String;
        final branchUid = (database.branchUid ?? '').trim();
        final suppress = branchUid.isNotEmpty;
        if (suppress) {
          await txn.insert('syn_queue', {
            'event_uid': marker,
            'direction': 'PULL',
            'table_name': 'app_settings',
            'record_uid': _diagSettingUid,
            'changes_json': '{}',
            'device_uid': (database.deviceId ?? 0).toString(),
            'branch_uid': branchUid,
            'created_at': now,
            'status': 'APPLYING',
          });
        }
        final existing = await txn.query(
          'app_settings',
          columns: ['setting_id'],
          where: 'scope_type=? AND scope_uid=? AND setting_key=?',
          whereArgs: [_diagScopeType, _diagScopeUid, _diagSettingKey],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.insert('app_settings', {
            'setting_uid': _diagSettingUid,
            'scope_type': _diagScopeType,
            'scope_uid': _diagScopeUid,
            'setting_key': _diagSettingKey,
            'value_json': encoded,
            'row_version': 1,
            'last_updated': now,
            'deleted_at_ms': null,
            'sync_status': 'SYNCED',
          });
        } else {
          await txn.update(
            'app_settings',
            {
              'value_json': encoded,
              'last_updated': now,
              'deleted_at_ms': null,
              'sync_status': 'SYNCED',
            },
            where: 'setting_id=?',
            whereArgs: [existing.single['setting_id']],
          );
        }
        if (suppress) {
          await txn.delete(
            'syn_queue',
            where: 'event_uid=?',
            whereArgs: [marker],
          );
        }
      });
    } catch (_) {
      // Diagnostic persistence must never break sync progress.
    }
  }

  Future<void> _recordCommandDiagnostic(
    Database db, {
    required String recordUid,
    required String code,
    required String message,
    int? branch,
    String? installation,
    bool scheduleBackoff = false,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final map = await _loadCommandDiagnostics(db);
    final prev = map[recordUid];
    final prevAttempts = (prev?['attempts'] is int)
        ? (prev!['attempts'] as int)
        : 0;
    final attempts = prevAttempts + 1;
    final backoffIdx = (attempts - 1).clamp(0, _holdBackoffSeconds.length - 1);
    final nextMs = scheduleBackoff
        ? now + (_holdBackoffSeconds[backoffIdx] * 1000)
        : null;
    map[recordUid] = {
      'code': code,
      'message': message,
      'attempts': attempts,
      'updated_ms': now,
    };
    if (scheduleBackoff && branch != null && installation != null) {
      await db.update(
        'syn_replica_commands',
        {'next_attempt_ms': nextMs},
        where:
            "branch_id=? AND installation_uid=? AND record_uid=? AND state='PENDING'",
        whereArgs: [branch, installation, recordUid],
      );
    }
    await _saveCommandDiagnostics(db, map);
  }

  Future<void> _clearCommandDiagnostics(
    Database db,
    Iterable<String> recordUids,
  ) async {
    final toRemove = recordUids.toSet();
    if (toRemove.isEmpty) return;
    final map = await _loadCommandDiagnostics(db);
    var changed = false;
    for (final uid in toRemove) {
      if (map.remove(uid) != null) changed = true;
    }
    if (changed) {
      await _saveCommandDiagnostics(db, map);
    }
  }

  static String _friendlyCommandLabel(
    String domain,
    String aggregateUid,
    String? bodyRaw,
  ) {
    try {
      if (bodyRaw != null && bodyRaw.isNotEmpty) {
        final decoded = jsonDecode(bodyRaw);
        if (decoded is Map) {
          final graph = decoded['canonical_graph'];
          if (graph is Map && graph['rows'] is List) {
            for (final entry in graph['rows'] as List) {
              if (entry is! Map) continue;
              final table = '${entry['table'] ?? ''}';
              final row = entry['row'];
              if (row is! Map) continue;
              if (table == 'pos_sales') {
                final saleNo = '${row['sale_no'] ?? ''}'.trim();
                if (saleNo.isNotEmpty) return 'Bill $saleNo';
              }
              if (table == 'fin_cash_sessions' && domain == 'cash_register') {
                final code = '${row['drawer_code'] ?? ''}'.trim();
                if (code.isNotEmpty) return 'Cash Register $code';
              }
              if (table == 'pos_purchases') {
                final no = '${row['purchase_no'] ?? ''}'.trim();
                if (no.isNotEmpty) return 'Purchase $no';
              }
              if (table == 'pos_returns') {
                final no = '${row['return_no'] ?? ''}'.trim();
                if (no.isNotEmpty) return 'Return $no';
              }
              if (table == 'fin_expenses') {
                final title = '${row['title'] ?? ''}'.trim();
                if (title.isNotEmpty) return 'Expense: $title';
              }
            }
          }
          final saleNo = '${decoded['sale_no'] ?? ''}'.trim();
          if (saleNo.isNotEmpty) return 'Bill $saleNo';
          final fields = decoded['fields'];
          if (fields is Map) {
            for (final key in [
              'customer_name',
              'product_name',
              'category_name',
              'supplier_name',
              'name',
            ]) {
              final v = '${fields[key] ?? ''}'.trim();
              if (v.isNotEmpty) return v;
            }
          }
          final settingCode = '${decoded['setting_code'] ?? ''}'.trim();
          if (settingCode.isNotEmpty) return 'Setting: $settingCode';
        }
      }
    } catch (_) {}
    final shortUid = aggregateUid.length > 14
        ? '${aggregateUid.substring(0, 14)}…'
        : aggregateUid;
    return '${domain.replaceAll('_', ' ')} ($shortUid)';
  }

  // A sequence collision may move an older revision behind its successor.
  /// Earliest due retry for a runnable command, in milliseconds since epoch.
  Future<int?> nextScheduledOutboxAttemptMs({Set<String>? enabledDomains}) async {
    final adapter = replica;
    if (adapter == null) return null;
    final allowed = enabledDomains == null
        ? adapter.domains
        : adapter.domains.intersection(enabledDomains);
    if (allowed.isEmpty) return null;
    try {
      final db = await database.open();
      final branch = await _branch(db);
      // A health refresh may run just after the deadline but before the
      // scheduled timer fires. Keep eligible overdue retries visible.
      final rows = await db.rawQuery(
        'SELECT MIN(c.next_attempt_ms) AS next_ms FROM syn_replica_commands c '
        "WHERE c.branch_id=? AND c.installation_uid=? AND c.state='PENDING' "
        'AND c.deleted_at_ms IS NULL AND c.next_attempt_ms IS NOT NULL '
        'AND c.aggregate_kind IN (${List.filled(allowed.length, '?').join(',')}) '
        'AND NOT EXISTS (SELECT 1 FROM syn_replica_commands prior WHERE '
        'prior.branch_id=c.branch_id AND prior.installation_uid=c.installation_uid '
        'AND prior.aggregate_kind=c.aggregate_kind AND prior.aggregate_uid=c.aggregate_uid '
        'AND $_priorRevision '
        "AND prior.state!='APPLIED' AND prior.deleted_at_ms IS NULL)",
        [branch, adapter.installation, ...allowed],
      );
      final raw = rows.firstOrNull?['next_ms'];
      return raw is int ? raw : null;
    } catch (_) {
      return null;
    }
  }

  /// Clears backoff timestamps on PENDING commands so a manual Retry tries now.
  Future<int> clearBackoffForRetry({String? recordUid}) async {
    final adapter = replica;
    if (adapter == null) return 0;
    final db = await database.open();
    final branch = await _branch(db);
    if (recordUid != null && recordUid.isNotEmpty) {
      return db.update(
        'syn_replica_commands',
        {'next_attempt_ms': null},
        where:
            "branch_id=? AND installation_uid=? AND record_uid=? AND state='PENDING' AND deleted_at_ms IS NULL",
        whereArgs: [branch, adapter.installation, recordUid],
      );
    }
    return db.update(
      'syn_replica_commands',
      {'next_attempt_ms': null},
      where:
          "branch_id=? AND installation_uid=? AND state='PENDING' AND deleted_at_ms IS NULL AND next_attempt_ms IS NOT NULL",
      whereArgs: [branch, adapter.installation],
    );
  }

  /// Returns all currently unsynced/held/conflicted local commands with friendly
  /// labels and saved diagnostic errors for the Sync Center UI.
  Future<List<SyncQueueItem>> inspectOutboxItems({int limit = 50}) async {
    final adapter = replica;
    try {
      final db = await database.open();
      final branch = await _branch(db);
      final diagnostics = await _loadCommandDiagnostics(db);
      final rows = await db.query(
        'syn_replica_commands',
        columns: [
          'record_uid',
          'aggregate_kind',
          'aggregate_uid',
          'command_body',
          'state',
          'local_seq',
          'modified_at_ms',
          'next_attempt_ms',
        ],
        where: adapter != null
            ? "branch_id=? AND installation_uid=? AND state!='APPLIED' AND deleted_at_ms IS NULL"
            : "branch_id=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
        whereArgs: adapter != null ? [branch, adapter.installation] : [branch],
        orderBy: 'local_seq ASC',
        limit: limit,
      );
      return rows.map((row) {
        final uid = '${row['record_uid']}';
        final domain = '${row['aggregate_kind']}';
        final aggUid = '${row['aggregate_uid']}';
        final state = '${row['state']}';
        final diag = diagnostics[uid];
        final diagMsg = diag?['message']?.toString();
        final fallbackMsg = state == 'CONFLICT'
            ? 'Another device updated this record on hosting first. Choose "Use Hosting" to keep hosting\'s version or "Force Sync Mine" to push your change.'
            : state == 'REJECTED'
            ? 'Hosting rejected this update (validation or permission rule). Choose "Use Hosting" to clear it or send an error report.'
            : null;
        return SyncQueueItem(
          recordUid: uid,
          domain: domain,
          aggregateUid: aggUid,
          label: _friendlyCommandLabel(
            domain,
            aggUid,
            row['command_body'] as String?,
          ),
          state: state,
          localSeq: (row['local_seq'] as int?) ?? 0,
          modifiedAtMs: (row['modified_at_ms'] as int?) ?? 0,
          attempts: (diag?['attempts'] as int?) ?? 0,
          errorCode: diag?['code']?.toString(),
          errorMessage: state == 'CONFLICT' && domain == 'sales_document'
              ? 'Another device edited this bill. Review both versions before choosing Use Hosting. Other bills can still sync.'
              : (diagMsg != null && diagMsg.isNotEmpty)
              ? diagMsg
              : fallbackMsg,
          nextAttemptMs: row['next_attempt_ms'] as int?,
        );
      }).toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  /// Resolves a conflicted/rejected non-financial command by discarding this
  /// device's superseded local edit (`deleted_at_ms = now`) so Hosting's
  /// authoritative state can sync cleanly.
  // The command archive records the decision, not successful reconciliation.
  // Only a committed newer projection proves a conflicting sale was replaced.
  Future<bool> hostingDecisionApplied(String recordUid) async {
    final adapter = replica;
    if (adapter == null) return false;
    final db = await database.open();
    final branch = await _branch(db);
    final result = await db.rawQuery(
      "SELECT c.aggregate_kind, c.base_revision, i.server_revision "
      "FROM syn_replica_commands c LEFT JOIN syn_replica_identity i "
      "ON i.branch_id=c.branch_id AND i.entity_kind=c.aggregate_kind "
      "AND i.entity_uid=c.aggregate_uid "
      "WHERE c.branch_id=? AND c.installation_uid=? AND c.record_uid=? "
      "AND c.deleted_at_ms IS NOT NULL",
      [branch, adapter.installation, recordUid],
    );
    if (result.length != 1) return false;
    final row = result.single;
    return row['aggregate_kind'] != 'sales_document' ||
        (row['server_revision'] as int? ?? 0) > (row['base_revision'] as int);
  }

  Future<bool> resolveConflictUseHosting(String recordUid) async {
    final adapter = replica;
    if (adapter == null) return false;
    final db = await database.open();
    final branch = await _branch(db);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final cleared = await db.transaction<bool>((txn) async {
      final rows = await txn.query(
        'syn_replica_commands',
        columns: ['aggregate_kind', 'aggregate_uid', 'state'],
        where:
            "branch_id=? AND installation_uid=? AND record_uid=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
        whereArgs: [branch, adapter.installation, recordUid],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final kind = '${rows.single['aggregate_kind']}';
      final aggUid = '${rows.single['aggregate_uid']}';
      if (kind == 'sales_document') {
        if (rows.single['state'] != 'CONFLICT' && rows.single['state'] != 'REJECTED') return false;
        final related = await txn.query('syn_replica_commands',
          columns: ['record_uid'],
          where: "branch_id=? AND aggregate_kind=? AND aggregate_uid=? AND record_uid!=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
          whereArgs: [branch, kind, aggUid, recordUid], limit: 1);
        if (related.isNotEmpty) return false;
      }
      if (!SyncQueueItem.useHostingConflictDomains.contains(kind)) {
        return false;
      }
      await txn.update(
        'syn_replica_commands',
        {'deleted_at_ms': now, 'modified_at_ms': now},
        where:
            'branch_id=? AND installation_uid=? AND record_uid=? AND deleted_at_ms IS NULL',
        whereArgs: [branch, adapter.installation, recordUid],
      );
      if (kind == 'sales_document') {
        await txn.delete(
          'syn_replica_checkpoints',
          where:
              "branch_id=? AND installation_uid=? AND stream_key IN ('general','page:sales')",
          whereArgs: [branch, adapter.installation],
        );
      } else if (kind.startsWith('regional_name_')) {
        await txn.update(
          'mst_regional_names',
          {'sync_status': 'SYNCED'},
          where: 'branch_id=? AND record_uid=?',
          whereArgs: [branch, aggUid],
        );
      }
      return true;
    });
    if (cleared) {
      await _clearCommandDiagnostics(db, [recordUid]);
      onDataApplied?.call();
    }
    return cleared;
  }

  /// Resolves a conflicted non-financial command by soft-deleting the stale
  /// conflicted row and enqueuing a fresh `force_overwrite: true` command with
  /// a new operation UID & sequence so Hosting cleanly applies this device's
  /// version and broadcasts it to all peer devices.
  Future<bool> resolveConflictForceSyncMine(String recordUid) async {
    final adapter = replica;
    if (adapter == null) return false;
    final db = await database.open();
    final branch = await _branch(db);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final requeued = await db.transaction<bool>((txn) async {
      final rows = await txn.query(
        'syn_replica_commands',
        where:
            "branch_id=? AND installation_uid=? AND record_uid=? AND state IN ('CONFLICT','REJECTED') AND deleted_at_ms IS NULL",
        whereArgs: [branch, adapter.installation, recordUid],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final old = rows.single;
      final kind = '${old['aggregate_kind']}';
      if (!SyncQueueItem.editableConflictDomains.contains(kind)) {
        return false;
      }
      final rawBody = '${old['command_body']}';
      final decoded = jsonDecode(rawBody);
      if (decoded is! Map) return false;
      final nextBodyMap = Map<String, Object?>.from(decoded);
      nextBodyMap['force_overwrite'] = true;
      final nextBody = jsonEncode(nextBodyMap);
      final nextHash = KallahCrypto.sha256Hex(utf8.encode(nextBody));
      final maxRow = (await txn.rawQuery(
        'SELECT COALESCE(MAX(local_seq),0)+1 AS seq FROM syn_replica_commands '
        'WHERE branch_id=? AND installation_uid=?',
        [branch, adapter.installation],
      )).single;
      final nextSeq = maxRow['seq'] as int;
      final newOpUid =
          'force-${(await txn.rawQuery('SELECT lower(hex(randomblob(16))) AS uid')).single['uid']}';
      await txn.update(
        'syn_replica_commands',
        {'deleted_at_ms': now, 'modified_at_ms': now},
        where: 'branch_id=? AND installation_uid=? AND record_uid=?',
        whereArgs: [branch, adapter.installation, recordUid],
      );
      var nextAggUid = '${old['aggregate_uid']}';
      if (kind == 'branch_settings' && nextAggUid.startsWith('setting:')) {
        nextAggUid = 'bset:${nextAggUid.substring('setting:'.length)}';
      }
      await txn.insert('syn_replica_commands', {
        'branch_id': branch,
        'record_uid': newOpUid,
        'installation_uid': adapter.installation,
        'local_seq': nextSeq,
        'aggregate_kind': old['aggregate_kind'],
        'aggregate_uid': nextAggUid,
        'base_revision': old['base_revision'],
        'actor_uid': old['actor_uid'],
        'policy_revision': old['policy_revision'],
        'function_key': old['function_key'],
        'command_body': nextBody,
        'request_hash': nextHash,
        'state': 'PENDING',
        'next_attempt_ms': null,
        'record_version': 1,
        'modified_at_ms': now,
        'deleted_at_ms': null,
      });
      return true;
    });
    if (requeued) {
      await _clearCommandDiagnostics(db, [recordUid]);
    }
    return requeued;
  }

  Future<Set<String>> pendingUnavailableDomains(Set<String> enabled) async {
    final db = await database.open();
    final rows = await db.rawQuery(
      'SELECT DISTINCT c.aggregate_kind FROM syn_replica_commands c '
      'JOIN org_branches b USING(branch_id) WHERE b.tenant_uid=? AND b.branch_uid=? '
      "AND c.installation_uid=? AND c.state='PENDING' AND c.deleted_at_ms IS NULL",
      [database.tenantUid, database.branchUid, replica?.installation],
    );
    return rows
        .map((r) => r['aggregate_kind'] as String)
        .toSet()
        .difference(enabled);
  }
}
