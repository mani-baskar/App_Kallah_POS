part of '../business_transaction_engine.dart';

/// Validated `work_items` domain adapter (`ops_work_items`).
abstract final class WorkItemsDomainAdapter {
  static Future<void> applyChange(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => applyAggregate(
    txn,
    branch: branch,
    recordUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyAggregate(
    Transaction txn, {
    required int branch,
    required String recordUid,
    required Map<String, Object?> aggregate,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final sourceKind = aggregate['source_kind']?.toString().trim() ?? '';
    final sourceUid = aggregate['source_uid']?.toString().trim() ?? '';
    final actionCode = aggregate['action_code']?.toString().trim() ?? '';
    final state = aggregate['state']?.toString().trim() ?? 'PENDING_REVIEW';
    final requestedBy =
        aggregate['requested_by']?.toString().trim() ?? 'system';
    final requestKey =
        aggregate['request_key']?.toString().trim() ?? 'wi:$recordUid';
    if (sourceKind.isEmpty || sourceUid.isEmpty || actionCode.isEmpty) {
      throw const FormatException('Invalid work_items aggregate');
    }
    final existing = await txn.query(
      'ops_work_items',
      columns: ['record_uid', 'record_version'],
      where: 'branch_id=? AND record_uid=?',
      whereArgs: [branch, recordUid],
      limit: 1,
    );
    if (existing.isEmpty) {
      await txn.insert('ops_work_items', {
        'branch_id': branch,
        'record_uid': recordUid,
        'source_kind': sourceKind,
        'source_uid': sourceUid,
        'action_code': actionCode,
        'state': state,
        'requested_by': requestedBy,
        'assignee_uid': aggregate['assignee_uid']?.toString(),
        'decided_by': aggregate['decided_by']?.toString(),
        'reason': aggregate['reason']?.toString(),
        'request_key': requestKey,
        'record_version': 1,
        'modified_at_ms': nowMs,
        'deleted_at_ms': aggregate['deleted'] == true ? nowMs : null,
      });
    } else {
      await txn.update(
        'ops_work_items',
        {
          'state': state,
          'assignee_uid': aggregate['assignee_uid']?.toString(),
          'decided_by': aggregate['decided_by']?.toString(),
          'reason': aggregate['reason']?.toString(),
          'record_version':
              ((existing.single['record_version'] as int?) ?? 1) + 1,
          'modified_at_ms': nowMs,
          'deleted_at_ms': aggregate['deleted'] == true ? nowMs : null,
        },
        where: 'branch_id=? AND record_uid=?',
        whereArgs: [branch, recordUid],
      );
    }
  }
}
