part of '../business_transaction_engine.dart';

extension SaleReconciliation on BusinessTransactionEngine {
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
    if (review.isNotEmpty && limit > 0) {
      final uid = review.first;
      if (!rows.any((row) => row['sale_uid'] == uid)) {
        priority = (await db.rawQuery(
          "SELECT sale_id,sale_uid FROM pos_sales WHERE branch_id=? AND sale_uid=? "
          "AND status IN ('POSTED','VOID') AND deleted_at_ms IS NULL LIMIT 1",
          [branch, uid],
        )).firstOrNull;
      }
      if (review.length > 1) {
        review..remove(uid)..add(uid);
        await prefs.setStringList('$key.review', review.toList());
      }
    }
    for (final row in [if (priority != null) priority, ...rows]) {
      if (!active()) break;
      final uid = row['sale_uid'] as String;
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
