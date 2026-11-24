import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 37 canonical `credit.*` function keys.
abstract final class CreditDuesFunctionKeys {
  static const overviewOpen = 'credit.overview.open';
  static const overviewKpis = 'credit.overview.kpis';
  static const overviewAging = 'credit.overview.aging';

  static const accountsList = 'credit.accounts.list';
  static const accountsCreate = 'credit.accounts.create';
  static const accountsLimit = 'credit.accounts.limit';

  static const supplierDuesList = 'credit.supplier_dues.list';
  static const supplierDuesPay = 'credit.supplier_dues.pay';

  static const collectionsList = 'credit.collections.list';
  static const collectionsRecord = 'credit.collections.record';

  static const settlementsList = 'credit.settlements.list';
  static const settlementsPost = 'credit.settlements.post';

  static const dueMgmtOverdue = 'credit.due_management.overdue';
  static const followUpLog = 'credit.follow_up.log';

  static const all = <String>[
    overviewOpen, overviewKpis, overviewAging,
    accountsList, accountsCreate, accountsLimit,
    supplierDuesList, supplierDuesPay,
    collectionsList, collectionsRecord,
    settlementsList, settlementsPost,
    dueMgmtOverdue, followUpLog,
  ];
}

class CreditDuesSnapshot {
  const CreditDuesSnapshot({
    required this.policy,
    required this.receivables,
    required this.payables,
    required this.settlements,
    required this.parties,
    required this.totalReceivablePaise,
    required this.totalPayablePaise,
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> receivables;
  final List<Map<String, Object?>> payables;
  final List<Map<String, Object?>> settlements;
  final List<Map<String, Object?>> parties;
  final int totalReceivablePaise;
  final int totalPayablePaise;
}

class CreditDuesService {
  CreditDuesService(this.database, {this.controller})
      : foundation = ModuleFoundation(
          database,
          moduleCode: 'credit_dues',
          controller: controller,
        );

  final AppDatabase database;
  final ControllingEngine? controller;
  final ModuleFoundation foundation;

  Future<CreditDuesSnapshot> load() async {
    final policy = await foundation.loadPolicy();
    final db = await database.open();
    final receivables = await db.query(
      'crd_obligations',
      where: "branch_id=? AND side='RECEIVABLE' AND deleted_at_ms IS NULL",
      whereArgs: [policy.branchId],
      orderBy: 'due_ms ASC',
    );
    final payables = await db.query(
      'crd_obligations',
      where: "branch_id=? AND side='PAYABLE' AND deleted_at_ms IS NULL",
      whereArgs: [policy.branchId],
      orderBy: 'due_ms ASC',
    );
    final settlements = await db.query(
      'fin_standalone_settlements',
      where: 'branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.branchId],
      orderBy: 'confirmed_ms DESC',
      limit: 100,
    );
    final parties = await db.query(
      'mst_parties',
      where: 'tenant_uid=? AND is_active=1 AND deleted_at_ms IS NULL',
      whereArgs: [policy.tenantUid],
      orderBy: 'party_name ASC',
    );
    final totRec = receivables.fold<int>(0, (s, r) => s + ModuleFoundation.number(r['principal_paise']));
    final totPay = payables.fold<int>(0, (s, r) => s + ModuleFoundation.number(r['principal_paise']));
    return CreditDuesSnapshot(
      policy: policy,
      receivables: receivables,
      payables: payables,
      settlements: settlements,
      parties: parties,
      totalReceivablePaise: totRec,
      totalPayablePaise: totPay,
    );
  }

  Future<void> createObligation({
    required String partyUid,
    required String direction,
    required int totalPaise,
    required String sourceRef,
  }) async {
    if (totalPaise <= 0) throw const FormatException('Amount must be positive.');
    final db = await database.open();
    final uid = await foundation.newUid(db, 'ob');
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final dir = direction.toUpperCase();
    await foundation.commitEnvelope<void>(
      canonicalKey: CreditDuesFunctionKeys.accountsCreate,
      domain: 'credit_obligation',
      aggregateUid: uid,
      auditAction: 'CREATE_OBLIGATION',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'crd_obligations',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': {
            'record_uid': uid,
            'side': dir,
            'party_uid': partyUid,
            'source_kind': 'MANUAL',
            'source_uid': sourceRef.trim().isEmpty ? uid : sourceRef.trim(),
            'principal_paise': totalPaise,
            'issue_ms': nowMs,
            'due_ms': nowMs + 7 * 86400000,
            'original_due_ms': nowMs + 7 * 86400000,
            'currency': 'INR',
            'state': 'OPEN',
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('crd_obligations', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'side': dir,
          'party_uid': partyUid,
          'source_kind': 'MANUAL',
          'source_uid': sourceRef.trim().isEmpty ? uid : sourceRef.trim(),
          'principal_paise': totalPaise,
          'issue_ms': nowMs,
          'due_ms': nowMs + 7 * 86400000,
          'original_due_ms': nowMs + 7 * 86400000,
          'currency': 'INR',
          'state': 'OPEN',
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
      },
    );
  }

  Future<void> settleObligation({
    required String obligationUid,
    required String partyUid,
    required String direction,
    required int amountPaise,
    required String method,
  }) async {
    if (amountPaise <= 0) throw const FormatException('Settlement amount must be positive.');
    final db = await database.open();
    final setUid = await foundation.newUid(db, 'set');
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: CreditDuesFunctionKeys.settlementsPost,
      domain: 'credit_obligation',
      aggregateUid: setUid,
      auditAction: 'SETTLE_OBLIGATION',
      commandBody: {
        'action': 'post',
        'fields': {
          'table': 'fin_standalone_settlements',
          'uid_col': 'record_uid',
          'uid_val': setUid,
          'row': {
            'record_uid': setUid,
            'source_kind': 'OBLIGATION',
            'source_uid': obligationUid,
            'leg_no': 1,
            'party_uid': partyUid,
            'direction': direction.toUpperCase() == 'RECEIVABLE' ? 'IN' : 'OUT',
            'method': method.toUpperCase(),
            'amount_paise': amountPaise,
            'state': 'CONFIRMED',
            'reference_code': obligationUid,
            'confirmed_ms': nowMs,
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('fin_standalone_settlements', {
          'branch_id': p.branchId,
          'record_uid': setUid,
          'source_kind': 'OBLIGATION',
          'source_uid': obligationUid,
          'leg_no': 1,
          'party_uid': partyUid,
          'user_uid': '${p.actorUserId ?? ''}',
          'direction': direction.toUpperCase() == 'RECEIVABLE' ? 'IN' : 'OUT',
          'method': method.toUpperCase(),
          'amount_paise': amountPaise,
          'state': 'CONFIRMED',
          'reference_code': obligationUid,
          'confirmed_ms': nowMs,
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
        final obRows = await txn.query(
          'crd_obligations',
          where: 'record_uid=?',
          whereArgs: [obligationUid],
          limit: 1,
        );
        if (obRows.isNotEmpty) {
          final open = ModuleFoundation.number(obRows.single['principal_paise']);
          final nextOpen = (open - amountPaise).clamp(0, open);
          await txn.update(
            'crd_obligations',
            {
              'principal_paise': nextOpen,
              'state': nextOpen == 0 ? 'SETTLED' : 'PARTIAL',
              'modified_at_ms': nowMs,
            },
            where: 'record_uid=?',
            whereArgs: [obligationUid],
          );
        }
      },
    );
  }
}
