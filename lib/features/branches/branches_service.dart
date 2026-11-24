import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 18 canonical `branches.*` function keys.
abstract final class BranchesFunctionKeys {
  static const overviewOpen = 'branches.overview.open';
  static const mgmtList = 'branches.branch_management.list';
  static const staffList = 'branches.staff_allocation.list';
  static const configView = 'branches.branch_configuration.view';
  static const transferList = 'branches.stock_transfer.list';
  static const transferCreate = 'branches.stock_transfer.create';
  static const perfSummary = 'branches.branch_performance.summary';
}

class BranchesSnapshot {
  const BranchesSnapshot({
    required this.policy,
    required this.branches,
    required this.transfers,
    required this.staffCount,
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> branches;
  final List<Map<String, Object?>> transfers;
  final int staffCount;
}

class BranchesService {
  BranchesService(this.database, {this.controller})
      : foundation = ModuleFoundation(
          database,
          moduleCode: 'branches',
          controller: controller,
        );

  final AppDatabase database;
  final ControllingEngine? controller;
  final ModuleFoundation foundation;

  Future<BranchesSnapshot> load() async {
    final policy = await foundation.loadPolicy();
    final db = await database.open();
    final branches = await db.query(
      'org_branches',
      where: 'tenant_uid=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.tenantUid],
      orderBy: 'name ASC',
    );
    final transfers = await db.query(
      'ops_document_steps',
      where: "branch_id=? AND step_kind='TRANSFER' AND deleted_at_ms IS NULL",
      whereArgs: [policy.branchId],
      orderBy: 'occurred_at_ms DESC',
      limit: 50,
    );
    final staffRow = (await db.rawQuery(
      "SELECT COUNT(1) AS cnt FROM org_users WHERE tenant_uid=? AND LOWER(status)='active' AND deleted_at_ms IS NULL",
      [policy.tenantUid],
    )).single;
    return BranchesSnapshot(
      policy: policy,
      branches: branches,
      transfers: transfers,
      staffCount: ModuleFoundation.number(staffRow['cnt']),
    );
  }

  Future<void> createTransferRequest({
    required String targetBranchCode,
    required String notes,
  }) async {
    if (targetBranchCode.trim().isEmpty) {
      throw const FormatException('Target branch code is required.');
    }
    final db = await database.open();
    final uid = await foundation.newUid(db, 'trn');
    final policy = await foundation.loadPolicy();
    final docNo = await foundation.nextCode(
      db,
      table: 'ops_document_steps',
      column: 'document_no',
      prefix: 'TRN',
      branchId: policy.branchId,
    );
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: BranchesFunctionKeys.transferCreate,
      domain: 'branch_ops',
      aggregateUid: uid,
      auditAction: 'CREATE_BRANCH_TRANSFER',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'ops_document_steps',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': {
            'record_uid': uid,
            'step_kind': 'TRANSFER',
            'document_no': docNo,
            'counterparty_ref': targetBranchCode.trim(),
            'state': 'OPEN',
            'note': notes.trim(),
            'occurred_at_ms': nowMs,
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('ops_document_steps', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'step_kind': 'TRANSFER',
          'document_no': docNo,
          'counterparty_ref': targetBranchCode.trim(),
          'state': 'OPEN',
          'note': notes.trim(),
          'occurred_at_ms': nowMs,
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
      },
    );
  }
}
