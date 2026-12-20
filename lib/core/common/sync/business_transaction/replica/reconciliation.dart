part of '../business_transaction_engine.dart';

extension SaleReconciliation on BusinessTransactionEngine {
  static bool transientCheck(Object error) =>
      error is TimeoutException || error is SocketException ||
      error is HttpException || error is TlsException ||
      (error is BackendHttpError &&
          (error.status == 408 || error.status == 429 || error.status >= 500));

  // Explicit refresh checks all posted UIDs even if the device has an up-to-date
  // feed cursor. Only missing bills need a full graph or a signed preview.
  Future<void> recoverMissingSales({
    required bool Function() active,
    required Set<String> enabledDomains,
    required Future<Object> Function(Transaction, String) capture,
  }) async {
    const domain = 'sales_document';
    final adapter = replica;
    if (adapter is! HttpBusinessReplica || !enabledDomains.contains(domain))
      return;
    final session = await sessionProvider();
    final db = await database.open();
    final branch = await _branch(db);
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final key = jsonEncode([
      'saleAudit1',
      session.environment,
      session.tenantUid,
      session.branchUid,
      branch,
      adapter.installation,
    ]);
    final review = (prefs.getStringList('$key.review') ?? []).toSet();
    final previous = (prefs.getStringList('$key.series') ?? []).toSet();
    previousSeriesReviews = previous.intersection(review).length;
    reconciliationReviews = review.length;
    var last = 0;
    Object? interrupted;
    while (active()) {
      final rows = await db.rawQuery(
        '''
        SELECT sale_id, sale_uid, sale_no, created_at_ms FROM pos_sales WHERE branch_id=? AND sale_id>?
          AND status='POSTED' AND deleted_at_ms IS NULL
        ORDER BY sale_id LIMIT 200
      ''',
        [branch, last],
      );
      if (rows.isEmpty) break;
      last = rows.last['sale_id'] as int;
      final ids = rows.map((r) => r['sale_uid'] as String).toList();
      final inventory = {
        'posted_uids': ids,
        'bill_hints': {
          for (final r in rows)
            r['sale_uid'] as String: [r['sale_no'], r['created_at_ms']],
        },
      };
      // Only retry the read. If an insert loses its response, the next
      // inventory check must establish whether hosting committed it.
      late final Map<String, Object?> result;
      for (var attempt = 0; ; attempt++) {
        if (!active()) throw const ReplicaHold('sync_paused');
        try {
          result = await adapter.verifyRecord(session, domain, ids.first, inventory);
          break;
        } catch (error) {
          if (attempt == 2 || !transientCheck(error) || error is BackendHttpError) rethrow;
          await Future<void>.delayed(Duration(milliseconds: attempt == 0 ? 450 : 1400));
        }
      }
      final missing = result['missing_uids'];
      final held = result['review_uids'];
      if (result['status'] != 'inventory' ||
          missing is! List ||
          held is! List ||
          !held.every((id) => id is String && missing.contains(id)) ||
          !missing.every((id) => id is String && ids.contains(id))) {
        throw const FormatException('Missing bill inventory unavailable');
      }
      // Older imported copies may belong to a previous numbering series.
      // Keep them visible for review without issuing one repair per old bill.
      final blocked = held.cast<String>().toSet();
      previous..removeAll(ids)..addAll(blocked);
      review.addAll(blocked);
      previousSeriesReviews = previous.intersection(review).length;
      reconciliationReviews = review.length;
      await prefs.setStringList('$key.series', previous.toList());
      await prefs.setStringList('$key.review', review.toList());
      for (final uid in missing.cast<String>().toSet().difference(blocked)) {
        if (!active()) throw const ReplicaHold('sync_paused');
        final current = await sessionProvider();
        if (current.tenantUid != session.tenantUid ||
            current.branchUid != session.branchUid ||
            current.deviceUid != session.deviceUid ||
            current.userId != session.userId ||
            !AppEnvironment.sameRoute(current, session))
          throw const ReplicaHold('session_changed');
        var verified = false;
        try {
          Future<Object> guarded(Transaction txn) async {
            if (!active()) throw const ReplicaHold('sync_paused');
            final graph = await capture(txn, uid);
            if (graph is! List ||
                !graph.any(
                  (e) =>
                      e is Map &&
                      e['table'] == 'pos_sales' &&
                      e['uid_val'] == uid &&
                      e['row'] is Map &&
                      e['row']['status'] == 'POSTED',
                )) {
              throw const ReplicaHold('bill_changed');
            }
            final roots = [
              uid,
              for (final e in graph)
                if (e is Map && e['table'] == 'fin_payments') e['uid_val'],
            ];
            final slots = List.filled(roots.length, '?').join(',');
            final pending = await txn.rawQuery(
              '''
              SELECT 1 FROM syn_replica_commands WHERE branch_id=? AND aggregate_kind=?
                AND aggregate_uid IN ($slots) AND state!='APPLIED' AND deleted_at_ms IS NULL
              UNION ALL SELECT 1 FROM syn_queue WHERE branch_uid=? AND direction='PUSH'
                AND status!='SYNCED' AND record_uid IN ($slots) LIMIT 1
            ''',
              [branch, domain, ...roots, session.branchUid, ...roots],
            );
            if (pending.isNotEmpty) throw const ReplicaHold('bill_pending');
            return graph;
          }

          final preview = await previewRecordRepair(
            domain: domain,
            uid: uid,
            capture: guarded,
            insertMissingOnly: true,
            runApply: (apply) => apply(),
          );
          if (active())
            verified = await preview.apply() == 'Verified with hosting';
        } catch (error) {
          if (transientCheck(error)) {
            interrupted = error;
            continue;
          }
          developer.log(
            'Missing bill requires verification: ${error is BackendHttpError ? error.code : error.runtimeType}',
            name: 'sync',
          );
        }
        if (verified) {
          review.remove(uid);
        } else {
          if (review.add(uid))
            await _reportHeld(session, domain, uid, 'missing');
        }
        reconciliationReviews = review.length;
        await prefs.setStringList('$key.review', review.toList());
      }
      if (rows.length < 200) break;
    }
    if (interrupted != null) throw interrupted;
    if (!active()) throw const ReplicaHold('sync_paused');
  }

  // Walk a bounded window independently of the normal stream checkpoint.
  Future<void> reconcileSales({
    required bool Function() active,
    required Set<String> enabledDomains,
    required Future<Object> Function(Transaction, String) capture,
    int limit = 2,
  }) async {
    const domain = 'sales_document';
    final adapter = replica;
    if (adapter is! HttpBusinessReplica ||
        !enabledDomains.contains(domain) ||
        !active())
      return;
    final session = await sessionProvider();
    final db = await database.open();
    final branch = await _branch(db);
    final key = jsonEncode([
      'saleAudit1',
      session.environment,
      session.tenantUid,
      session.branchUid,
      branch,
      adapter.installation,
    ]);
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final review = (prefs.getStringList('$key.review') ?? []).toSet();
    final previous = (prefs.getStringList('$key.series') ?? []).toSet();
    previousSeriesReviews = previous.intersection(review).length;
    reconciliationReviews = review.length;
    final now = DateTime.now().millisecondsSinceEpoch;
    final elapsed = now - (prefs.getInt('$key.time') ?? 0);
    if (elapsed >= 0 && elapsed < 55000) return;
    final cursor = prefs.getInt(key);
    Future<List<Map<String, Object?>>> batch(int? before) => db.rawQuery(
      """
      SELECT sale_id,sale_uid FROM pos_sales s
      WHERE branch_id=? AND status IN ('POSTED','VOID') AND deleted_at_ms IS NULL
      AND NOT EXISTS (SELECT 1 FROM syn_replica_commands c WHERE c.branch_id=s.branch_id
        AND c.aggregate_kind='sales_document' AND c.aggregate_uid=s.sale_uid
        AND c.state!='APPLIED' AND c.deleted_at_ms IS NULL)
      ${before == null ? '' : 'AND sale_id < ?'}
      ORDER BY sale_id DESC LIMIT ?
    """,
      [branch, if (before != null) before, limit],
    );
    var rows = await batch(cursor);
    if (rows.isEmpty && cursor != null) rows = await batch(null);
    if (!active()) return;
    await prefs.setInt('$key.time', now);
    // Recheck one previously flagged bill without displacing the normal
    // audit window. A repaired conflict should not wait a full branch scan.
    Map<String, Object?>? priority;
    final retryable = review.difference(previous);
    if (retryable.isNotEmpty && limit > 0) {
      final uid = retryable.first;
      if (!rows.any((row) => row['sale_uid'] == uid)) {
        priority = (await db.rawQuery(
          "SELECT sale_id,sale_uid FROM pos_sales WHERE branch_id=? AND sale_uid=? "
          "AND status IN ('POSTED','VOID') AND deleted_at_ms IS NULL LIMIT 1",
          [branch, uid],
        )).firstOrNull;
      }
      if (review.length > 1) {
        review
          ..remove(uid)
          ..add(uid);
        await prefs.setStringList('$key.review', review.toList());
      }
    }
    for (final row in [if (priority != null) priority, ...rows]) {
      if (!active()) break;
      final uid = row['sale_uid'] as String;
      if (previous.contains(uid)) {
        if (!identical(row, priority)) await prefs.setInt(key, row['sale_id'] as int);
        continue;
      }
      try {
        await syncRecord(
          domain: domain,
          uid: uid,
          active: active,
          capture: (txn) => capture(txn, uid),
          enabledDomains: enabledDomains,
          onAutomaticResult: (status) async {
            if (status == 'match') {
              review.remove(uid);
            } else if (review.add(uid)) {
              await _reportHeld(session, domain, uid, status);
            }
            reconciliationReviews = review.length;
            await prefs.setStringList('$key.review', review.toList());
          },
        );
      } catch (error) {
        developer.log(
          'Sale verification deferred: ${error.runtimeType}',
          name: 'sync',
        );
      }
      if (active() && !identical(row, priority)) {
        await prefs.setInt(key, row['sale_id'] as int);
      }
    }
  }
}
